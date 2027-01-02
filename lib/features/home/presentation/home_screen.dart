import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/flow_entrance.dart';
import '../../../core/utils/format_dates.dart';
import '../../../core/widgets/common.dart';
import '../../auth/data/session_client.dart';
import '../../auth/domain/session_identity.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../auth/presentation/session_expired_dialog.dart';
import '../../update/presentation/app_update_controller.dart';
import '../../update/presentation/app_update_layer.dart';
import '../../visits/data/location_service.dart';
import '../../visits/data/tracking_api.dart';
import '../../visits/data/tracking_store.dart';
import '../../visits/data/visit_api.dart';
import '../../visits/domain/medical_visit.dart';
import '../../visits/presentation/day_selector.dart';
import '../../visits/presentation/doctor_change_notice.dart';
import '../../visits/presentation/event_details_dialog.dart';
import '../../visits/presentation/finish_visit_dialog.dart';
import '../../visits/presentation/reschedule_dialog.dart';
import '../../visits/presentation/visit_controller.dart';
import '../../visits/presentation/visit_details_dialog.dart';
import '../../visits/presentation/visit_schedule.dart';
import '../../visits/presentation/work_plan_card.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    this.updates,
    this.visitController,
  });

  final AuthController controller;
  final AppUpdateController? updates;

  /// Solo para pruebas; la app crea el suyo.
  final VisitController? visitController;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final SessionIdentity _identity;
  late final String? _profile;
  late final VisitController _visitController;

  /// Visita que se está iniciando: solo su tarjeta muestra el avance.
  int? _startingId;
  final _scrollController = ScrollController();
  late final Timer _clock;
  bool _expiredShown = false;

  @override
  void initState() {
    super.initState();
    final session = widget.controller.session!;
    final client = SessionClient(widget.controller);
    _identity = SessionIdentity.fromToken(session.accessToken);
    _profile = session.profileLabel;
    _visitController =
        widget.visitController ??
        VisitController(
          gateway: VisitApi(client: client),
          trackingGateway: TrackingApi(client: client),
          trackingStore: const SecureTrackingStore(),
          locationGateway: DeviceLocationService(),
          accessToken: session.accessToken,
          userId: _identity.userId ?? -1,
        );
    widget.controller.addListener(_onSessionChanged);
    _visitController.loadVisits();
    // El horario de visitas abre y cierra con la pantalla abierta.
    _clock = Timer.periodic(const Duration(minutes: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _clock.cancel();
    widget.controller.removeListener(_onSessionChanged);
    _scrollController.dispose();
    if (widget.visitController == null) _visitController.dispose();
    super.dispose();
  }

  void _onSessionChanged() {
    if (!widget.controller.isSessionExpired || _expiredShown) return;
    _expiredShown = true;
    showAppDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => SessionExpiredDialog(
        onRetry: () {
          // Cierra también la ventana que estuviera abierta debajo.
          Navigator.popUntil(dialogContext, (route) => route.isFirst);
          widget.controller.closeExpiredSession();
        },
      ),
    );
  }

  Future<void> _startVisit(MedicalVisit visit) async {
    setState(() => _startingId = visit.id);
    final started = await _visitController.startVisit(visit);
    if (!mounted) return;
    setState(() => _startingId = null);
    if (started) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Visita iniciada y ubicación registrada.'),
        ),
      );
    } else if (_scrollController.hasClients) {
      // El aviso sale arriba de la lista: se sube para que se vea.
      _scrollController.animateTo(
        0,
        duration: AppMotion.content,
        curve: AppMotion.enter,
      );
    }
  }

  Future<void> _finishVisit() async {
    if (_visitController.activeVisit == null) return;
    final summary = await showAppDialog<VisitSummary>(
      context: context,
      barrierDismissible: false,
      builder: (context) => FinishVisitDialog(controller: _visitController),
    );
    if (!mounted || summary == null) return;
    await showAppDialog<void>(
      context: context,
      builder: (context) => _VisitSummaryDialog(
        summary: summary,
        visitorName: _identity.displayName,
      ),
    );
  }

  Future<void> _rescheduleVisit(MedicalVisit visit) async {
    final newStart = await showAppDialog<DateTime>(
      context: context,
      barrierDismissible: false,
      builder: (context) =>
          RescheduleDialog(controller: _visitController, visit: visit),
    );
    if (!mounted || newStart == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Visita reagendada para ${formatDateTime(newStart)}.'),
      ),
    );
    await _visitController.loadVisits(day: newStart);
  }

  /// «Visitas de 08:00 a 21:00, lun a vie», según lo que tenga configurado.
  String? get _schedule {
    final limits = _visitController.limits;
    final parts = [
      if (limits.hoursLabel case final hours?) 'de $hours',
      ?limits.daysLabel,
    ];
    return parts.isEmpty ? null : 'Visitas ${parts.join(', ')}';
  }

  Future<void> _showDetails(MedicalVisit visit) => showAppDialog<void>(
    context: context,
    builder: (context) => visit.event == null
        ? VisitDetailsDialog(controller: _visitController, visit: visit)
        : EventDetailsDialog(controller: _visitController, visit: visit),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const BrandTitle(),
        actions: [
          IconButton(
            tooltip: 'Cerrar sesión',
            onPressed: widget.controller.signOut,
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: Listenable.merge([_visitController, widget.updates]),
          builder: (context, _) => RefreshIndicator(
            onRefresh: _visitController.loadVisits,
            child: CustomScrollView(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
                  sliver: SliverToBoxAdapter(
                    child: FlowEntrance(
                      child: _UserCard(
                        name: _identity.displayName,
                        profile: _profile,
                        schedule: _schedule,
                      ),
                    ),
                  ),
                ),
                if (widget.updates?.downloadUrl case final uri?)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    sliver: SliverToBoxAdapter(
                      child: FlowEntrance(child: UpdateSection(uri: uri)),
                    ),
                  ),
                if (_visitController.errorMessage case final message?)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    sliver: SliverToBoxAdapter(
                      child: ErrorNotice(
                        message: message,
                        actionLabel: _visitController.visits.isEmpty
                            ? 'Reintentar'
                            : 'Actualizar lista',
                        onAction: _visitController.activeVisit == null
                            ? _visitController.loadVisits
                            : null,
                      ),
                    ),
                  ),
                if (_visitController.activeVisit case final active?)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    sliver: SliverToBoxAdapter(
                      child: FlowEntrance(
                        key: ValueKey(active.visit.id),
                        duration: AppMotion.emphasis,
                        distance: AppMotion.emphasisDistance,
                        child: _ActiveVisitCard(
                          active: active,
                          limitLabel: _visitController.limits.endLabel,
                          block: _visitController.completionBlock,
                          isBusy: _visitController.isCapturingLocation,
                          onFinish: _finishVisit,
                          onReschedule: () => _rescheduleVisit(active.visit),
                          onShowDetails: () => _showDetails(active.visit),
                        ),
                      ),
                    ),
                  )
                else ...[
                  if (_visitController.plan case final plan?)
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                      sliver: SliverToBoxAdapter(
                        child: FlowEntrance(
                          child: WorkPlanCard(
                            plan: plan,
                            isWorkDay: plan.limits.isWorkDay(
                              _visitController.now(),
                            ),
                          ),
                        ),
                      ),
                    ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    sliver: SliverToBoxAdapter(
                      child: DaySelector(
                        days: _visitController.days,
                        today: _visitController.today,
                        selected: _visitController.selectedDay,
                        countOf: (day) => _visitController.visitsOn(day).length,
                        onSelected: _visitController.isCapturingLocation
                            ? null
                            : _visitController.selectDay,
                        onMoveWeek: _visitController.isCapturingLocation
                            ? null
                            : _visitController.moveWeek,
                      ),
                    ),
                  ),
                  ..._visitList(),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _visitList() {
    final day = _visitController.selectedDay;
    final isToday = _visitController.isTodaySelected;
    final visits = _visitController.visitsOn(day);
    if (_visitController.isLoading) {
      return const [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 28),
          sliver: SliverToBoxAdapter(child: VisitListSkeleton()),
        ),
      ];
    }
    if (visits.isEmpty) {
      // Si la carga falló no se sabe si hay visitas: basta con el aviso.
      if (_visitController.errorMessage != null) return const [];
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: FlowEntrance(
            key: ValueKey(day),
            child: EmptyState(
              icon: Icons.event_available_outlined,
              title: isToday
                  ? 'No tienes visitas ni eventos para hoy'
                  : 'No tienes visitas ni eventos para este día',
              message: 'Desliza hacia abajo para actualizar.',
            ),
          ),
        ),
      ];
    }
    final isPast = _visitController.isPastSelected;
    final pending = visits.where((visit) => visit.canStart);
    final block = isPast && pending.isNotEmpty
        ? 'Este día ya pasó: sus visitas solo se pueden consultar desde la app.'
        : isToday
        ? pending.map(_visitController.startBlock).nonNulls.firstOrNull
        : null;
    return [
      if (block != null)
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          sliver: SliverToBoxAdapter(child: InfoNotice(block)),
        ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        sliver: SliverToBoxAdapter(
          child: FlowEntrance(
            key: ValueKey(day),
            child: _SectionHeader(
              title: isToday ? 'Agenda de hoy' : formatFullWeekdayDate(day),
              events: visits.where((visit) => visit.event != null).length,
              total: visits.length,
            ),
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
        sliver: SliverList.separated(
          itemCount: visits.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final visit = visits[index];
            return FlowEntrance(
              key: ValueKey(visit.id),
              delay: AppMotion.stagger * (index % 3),
              child: _VisitCard(
                visit: visit,
                canStart:
                    visit.canStart &&
                    isToday &&
                    _visitController.startBlock(visit) == null,
                canReschedule: visit.canReschedule && !isPast,
                isStarting: _startingId == visit.id,
                isBusy: _visitController.isCapturingLocation,
                onStart: () => _startVisit(visit),
                onReschedule: () => _rescheduleVisit(visit),
                onShowDetails: () => _showDetails(visit),
              ),
            );
          },
        ),
      ),
    ];
  }
}

/// Quién tiene la sesión abierta, con qué perfil y qué día es.
class _UserCard extends StatelessWidget {
  const _UserCard({
    required this.name,
    required this.profile,
    required this.schedule,
  });

  final String name;
  final String? profile;

  /// Horario y días en que puede hacer visitas.
  final String? schedule;

  String get _initials => name
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .take(2)
      .map((word) => word.characters.first.toUpperCase())
      .join();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return SurfaceCard(
      child: Row(
        children: [
          ExcludeSemantics(
            child: CircleAvatar(
              radius: 28,
              backgroundColor: colors.brand,
              child: Text(
                _initials,
                textScaler: TextScaler.noScaling,
                style: const TextStyle(
                  color: AppColors.onBrand,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Sesión iniciada como',
                  style: TextStyle(color: colors.textMuted, fontSize: 12),
                ),
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.textStrong,
                    fontSize: 20,
                    height: 1.25,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (profile case final profile?) ...[
                  const SizedBox(height: 6),
                  StatusPill(
                    label: profile,
                    tone: StatusTone.brand,
                    icon: Icons.badge_outlined,
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 16,
                      color: colors.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        formatFullWeekdayDate(DateTime.now()),
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                if (schedule case final schedule?) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(
                        Icons.schedule_rounded,
                        size: 16,
                        color: colors.textSecondary,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          schedule,
                          style: TextStyle(
                            color: colors.textSecondary,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.total,
    required this.events,
  });

  final String title;
  final int total;
  final int events;

  String get _summary {
    final visits = total - events;
    return [
      if (visits > 0) visits == 1 ? '1 visita' : '$visits visitas',
      if (events > 0) events == 1 ? '1 evento' : '$events eventos',
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 6,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        StatusPill(label: _summary, tone: StatusTone.count),
      ],
    );
  }
}

class _VisitCard extends StatelessWidget {
  const _VisitCard({
    required this.visit,
    required this.canStart,
    required this.canReschedule,
    required this.isStarting,
    required this.isBusy,
    required this.onStart,
    required this.onReschedule,
    required this.onShowDetails,
  });

  final MedicalVisit visit;
  final bool canStart;
  final bool canReschedule;
  final bool isStarting;
  final bool isBusy;
  final VoidCallback onStart;
  final VoidCallback onReschedule;
  final VoidCallback onShowDetails;

  @override
  Widget build(BuildContext context) {
    final recorded = _recordedRange(visit);
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Text(
                plannedRange(visit),
                style: TextStyle(
                  color: context.colors.textSecondary,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              _VisitStatusPill(visit: visit),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            visit.doctorName,
            style: TextStyle(
              color: context.colors.textStrong,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (visit.event case final event?) ...[
            const SizedBox(height: 10),
            _DetailLine(
              icon: Icons.event_note_outlined,
              text: 'Evento: ${event.typeName ?? 'sin tipo'}',
            ),
          ],
          if (visit.clinicName case final clinic?) ...[
            const SizedBox(height: 10),
            _DetailLine(icon: Icons.local_hospital_outlined, text: clinic),
          ],
          if (visit.specialtyName case final specialty?) ...[
            const SizedBox(height: 6),
            _DetailLine(icon: Icons.medical_services_outlined, text: specialty),
          ],
          if (visit.doctorChange case final change? when visit.canStart) ...[
            const SizedBox(height: 12),
            DoctorChangeNotice(change),
          ],
          if (recorded != null) ...[
            const SizedBox(height: 6),
            _DetailLine(icon: Icons.timer_outlined, text: recorded),
          ],
          if (canStart) ...[
            const SizedBox(height: 16),
            PrimaryButton(
              label: 'Iniciar visita',
              icon: Icons.play_arrow_rounded,
              busy: isStarting,
              busyLabel: 'Registrando ubicación…',
              onPressed: isBusy ? null : onStart,
            ),
          ],
          SizedBox(height: canStart ? 10 : 16),
          _VisitActions(
            onShowDetails: onShowDetails,
            onReschedule: isBusy ? null : onReschedule,
            canReschedule: canReschedule,
          ),
        ],
      ),
    );
  }
}

/// Acciones secundarias de una visita: juntas si caben, una bajo otra si no.
class _VisitActions extends StatelessWidget {
  const _VisitActions({
    required this.onShowDetails,
    required this.onReschedule,
    this.canReschedule = true,
  });

  final VoidCallback onShowDetails;
  final VoidCallback? onReschedule;
  final bool canReschedule;

  @override
  Widget build(BuildContext context) {
    final details = OutlinedButton.icon(
      onPressed: onShowDetails,
      icon: const Icon(Icons.info_outline_rounded, size: 20),
      label: const Text('Ver detalles'),
    );
    if (!canReschedule) return details;
    final reschedule = OutlinedButton.icon(
      onPressed: onReschedule,
      icon: const Icon(Icons.event_repeat_rounded, size: 20),
      label: const Text('Reagendar'),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final needed = 280 * MediaQuery.textScalerOf(context).scale(14) / 14;
        if (constraints.maxWidth < needed) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [details, const SizedBox(height: 10), reschedule],
          );
        }
        return Row(
          children: [
            Expanded(child: details),
            const SizedBox(width: 10),
            Expanded(child: reschedule),
          ],
        );
      },
    );
  }
}

class _ActiveVisitCard extends StatelessWidget {
  const _ActiveVisitCard({
    required this.active,
    required this.limitLabel,
    required this.block,
    required this.isBusy,
    required this.onFinish,
    required this.onReschedule,
    required this.onShowDetails,
  });

  final ActiveVisit active;

  /// Hora en que termina su horario de visitas.
  final String? limitLabel;

  /// Por qué ya no se puede completar desde la app.
  final String? block;
  final bool isBusy;
  final VoidCallback onFinish;
  final VoidCallback onReschedule;
  final VoidCallback onShowDetails;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Align(
            alignment: Alignment.centerLeft,
            child: StatusPill(
              label: 'Visita en curso',
              tone: StatusTone.brand,
              leading: _PulseDot(),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            active.visit.doctorName,
            style: TextStyle(
              color: context.colors.textStrong,
              fontSize: 22,
              height: 1.2,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (active.visit.clinicName case final clinic?) ...[
            const SizedBox(height: 10),
            _DetailLine(icon: Icons.local_hospital_outlined, text: clinic),
          ],
          if (active.visit.specialtyName case final specialty?) ...[
            const SizedBox(height: 6),
            _DetailLine(icon: Icons.medical_services_outlined, text: specialty),
          ],
          const SizedBox(height: 16),
          InsetPanel(
            children: [
              InfoField(
                icon: Icons.schedule_rounded,
                label: 'Horario programado',
                value: plannedRange(active.visit),
              ),
              InfoField(
                icon: Icons.play_circle_outline_rounded,
                label: 'Inicio',
                value: formatTime(active.startedAt),
              ),
              if (limitLabel case final limit?)
                InfoField(
                  icon: Icons.timer_off_outlined,
                  label: 'Hora límite para completarla',
                  value: limit,
                ),
              InfoField(
                icon: Icons.place_outlined,
                label: 'Ubicación inicial',
                value: 'Registrada',
              ),
            ],
          ),
          if (block case final block?) ...[
            const SizedBox(height: 16),
            InfoNotice(block),
          ],
          const SizedBox(height: 20),
          _VisitActions(
            onShowDetails: onShowDetails,
            onReschedule: isBusy ? null : onReschedule,
          ),
          const SizedBox(height: 10),
          PrimaryButton(
            label: 'Finalizar visita',
            icon: Icons.stop_rounded,
            onPressed: isBusy ? null : onFinish,
          ),
        ],
      ),
    );
  }
}

class _VisitSummaryDialog extends StatelessWidget {
  const _VisitSummaryDialog({required this.summary, required this.visitorName});

  final VisitSummary summary;
  final String visitorName;

  @override
  Widget build(BuildContext context) {
    final duration = summary.finishedAt.difference(summary.startedAt);
    return AlertDialog(
      icon: CircleAvatar(
        backgroundColor: context.colors.successSurface,
        foregroundColor: context.colors.success,
        child: Icon(Icons.check_rounded),
      ),
      title: const Text('Visita completada', textAlign: TextAlign.center),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            InsetPanel(
              children: [
                InfoField(
                  icon: Icons.person_outline_rounded,
                  label: 'Médico',
                  value: summary.visit.doctorName,
                ),
                InfoField(
                  icon: Icons.badge_outlined,
                  label: 'Visitador',
                  value: visitorName,
                ),
              ],
            ),
            const SizedBox(height: 10),
            InsetPanel(
              children: [
                InfoField(
                  icon: Icons.play_circle_outline_rounded,
                  label: 'Inicio',
                  value: formatDateTime(summary.startedAt),
                ),
                InfoField(
                  icon: Icons.stop_circle_outlined,
                  label: 'Final',
                  value: formatDateTime(summary.finishedAt),
                ),
                InfoField(
                  icon: Icons.timer_outlined,
                  label: 'Duración',
                  value: formatDuration(duration),
                ),
              ],
            ),
            if (summary.closingComment case final comment?) ...[
              const SizedBox(height: 10),
              InsetPanel(
                children: [
                  InfoField(
                    icon: Icons.sticky_note_2_outlined,
                    label: 'Comentario de cierre',
                    value: comment,
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            InsetPanel(
              children: [
                InfoField(
                  icon: Icons.place_outlined,
                  label: 'Ubicación inicial',
                  value: 'Registrada',
                ),
                InfoField(
                  icon: Icons.flag_outlined,
                  label: 'Ubicación final',
                  value: 'Registrada',
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'La visita quedó completada en Interactive Core.',
              style: TextStyle(color: context.colors.textMuted, fontSize: 12),
            ),
          ],
        ),
      ),
      actions: [
        PrimaryButton(
          label: 'Entendido',
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );
  }
}

class _VisitStatusPill extends StatelessWidget {
  const _VisitStatusPill({required this.visit});

  final MedicalVisit visit;

  @override
  Widget build(BuildContext context) {
    final status = visit.status.trim().toLowerCase();
    final (tone, icon) = switch (status) {
      'pendiente' => (StatusTone.warning, Icons.schedule_rounded),
      'completada' ||
      'aprobada' => (StatusTone.success, Icons.check_circle_outline_rounded),
      'vencida' ||
      'rechazada' => (StatusTone.danger, Icons.error_outline_rounded),
      'reagendada' => (StatusTone.rescheduled, Icons.event_repeat_rounded),
      'cancelada' => (StatusTone.neutral, Icons.cancel_outlined),
      _ => (StatusTone.neutral, Icons.info_outline_rounded),
    };
    return StatusPill(label: visit.status, tone: tone, icon: icon);
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: context.colors.iconMuted),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 14))),
      ],
    );
  }
}

class _PulseDot extends StatelessWidget {
  const _PulseDot();

  @override
  Widget build(BuildContext context) {
    final dot = SizedBox.square(
      dimension: 8,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: context.colors.success,
          shape: BoxShape.circle,
        ),
      ),
    );

    return SizedBox.square(
      dimension: 14,
      child: Center(
        child: MediaQuery.disableAnimationsOf(context)
            ? dot
            : TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: AppMotion.brand,
                curve: AppMotion.enter,
                child: dot,
                builder: (context, progress, child) => Stack(
                  alignment: Alignment.center,
                  children: [
                    Transform.scale(
                      scale: 1 + progress * .8,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: context.colors.success.withValues(
                            alpha: .34 * (1 - progress),
                          ),
                          shape: BoxShape.circle,
                        ),
                        child: const SizedBox.square(dimension: 10),
                      ),
                    ),
                    child!,
                  ],
                ),
              ),
      ),
    );
  }
}

/// Horario real de una visita ya marcada, si el servidor lo devolvió.
String? _recordedRange(MedicalVisit visit) {
  final tracking = visit.trackingSummary;
  final start = tracking?.startedAtDevice;
  final end = tracking?.finishedAtDevice;
  if (tracking?.status != 'COMPLETED' || start == null || end == null) {
    return null;
  }
  return 'Marcación: ${formatTime(start)} – ${formatTime(end)}';
}
