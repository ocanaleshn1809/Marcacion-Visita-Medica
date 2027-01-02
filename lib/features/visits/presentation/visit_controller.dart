import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../data/location_service.dart';
import '../data/tracking_api.dart';
import '../data/tracking_store.dart';
import '../data/visit_api.dart';
import '../domain/medical_visit.dart';
import '../domain/special_event.dart';
import '../domain/tracking_models.dart';
import '../domain/visit_details.dart';
import '../domain/visit_evaluation.dart';
import '../domain/visit_limits.dart';
import '../domain/work_plan.dart';

class VisitController extends ChangeNotifier {
  VisitController({
    required this.gateway,
    required this.trackingGateway,
    required this.trackingStore,
    required this.locationGateway,
    required this.accessToken,
    required this.userId,
    this.now = DateTime.now,
  });

  final VisitGateway gateway;
  final TrackingGateway trackingGateway;
  final TrackingStore trackingStore;
  final LocationGateway locationGateway;
  final String accessToken;
  final int userId;

  /// Reloj; solo se cambia en las pruebas.
  final DateTime Function() now;

  /// Visitas de hoy y de la semana cargada.
  List<MedicalVisit> visits = const [];
  late DateTime today = _currentDay();
  late DateTime selectedDay = today;
  ActiveVisit? activeVisit;

  /// Meta y avance del día; null hasta que el servidor lo entregue.
  WorkPlan? plan;

  /// Sin límites mientras no se conozcan: el servidor decide al guardar.
  VisitLimits get limits => plan?.limits ?? const VisitLimits();
  bool isLoading = false;
  bool isCapturingLocation = false;
  String? errorMessage;

  /// Lunes de la última semana que respondió el servidor.
  DateTime? _loadedWeek;
  int _loadId = 0;

  /// Semana del día elegido, de lunes a domingo.
  List<DateTime> get days => [
    for (var i = 0; i < 7; i++)
      DateTime(_week.year, _week.month, _week.day + i),
  ];

  DateTime get _week => DateTime(
    selectedDay.year,
    selectedDay.month,
    selectedDay.day - selectedDay.weekday + 1,
  );

  bool get isTodaySelected => selectedDay == today;

  bool get isPastSelected => selectedDay.isBefore(today);

  List<MedicalVisit> visitsOn(DateTime day) => [
    for (final visit in visits)
      if (visit.isOn(day)) visit,
  ];

  /// Muestra el día de [date] y, si es de otra semana, la carga.
  Future<void> selectDay(DateTime date) async {
    final day = DateTime(date.year, date.month, date.day);
    if (day == selectedDay) return;
    selectedDay = day;
    if (_week != _loadedWeek) return loadVisits();
    notifyListeners();
  }

  /// Pasa a otra semana, conservando el día: -1 la anterior, 1 la siguiente.
  Future<void> moveWeek(int weeks) => selectDay(
    DateTime(selectedDay.year, selectedDay.month, selectedDay.day + 7 * weeks),
  );

  DateTime _currentDay() {
    final current = now();
    return DateTime(current.year, current.month, current.day);
  }

  bool _isDisposed = false;

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }

  void _notifyIfActive() {
    if (!_isDisposed) notifyListeners();
  }

  Future<void> _refreshPlan() async {
    try {
      plan = await gateway.getPlan(accessToken: accessToken);
    } catch (_) {
      // Se queda el anterior; el servidor valida de todos modos.
    }
  }

  /// Por qué no se puede iniciar [visit] ahora, o null si se puede.
  String? startBlock(MedicalVisit visit) {
    if (_isReopened(visit)) return null;
    if (!limits.isWorkDay(now())) {
      return 'Hoy no es un día laboral en tu configuración. '
          'Tus días de visita son ${limits.daysLabel}.';
    }
    if (!limits.allowsHours(now())) {
      return 'Estás fuera de tu horario de visitas. '
          'Puedes iniciar visitas de ${limits.hoursLabel}.';
    }
    return null;
  }

  /// Por qué ya no se puede completar la visita en curso desde la app.
  String? get completionBlock {
    final current = activeVisit;
    if (current == null || _isReopened(current.visit)) return null;
    final started = current.startedAt.toLocal();
    if (DateTime(started.year, started.month, started.day) != _currentDay()) {
      return 'La visita se inició otro día y ya no se puede completar aquí. '
          'Pide a tu coordinador que la reabra.';
    }
    if (limits.allowsHours(started, now())) return null;
    return 'La marcación quedó fuera de tu horario de visitas '
        '(${limits.hoursLabel}). Completa la visita en Interactive Core o, si '
        'ya venció, pide a tu coordinador que la reabra.';
  }

  bool _isReopened(MedicalVisit visit) =>
      visit.reopenedUntil?.isAfter(now()) ?? false;

  /// Carga la semana de [day] o, si no se indica, la del día elegido.
  Future<void> loadVisits({DateTime? day}) async {
    // Al cambiar de semana seguido, solo cuenta la última que se pidió.
    final loadId = ++_loadId;
    final wasToday = isTodaySelected;
    isLoading = true;
    errorMessage = null;
    today = _currentDay();
    if (day != null) {
      selectedDay = DateTime(day.year, day.month, day.day);
    } else if (wasToday) {
      selectedDay = today;
    }
    final week = _week;
    final weekDays = days;
    _notifyIfActive();
    try {
      final planRefresh = _refreshPlan();
      final results = await Future.wait([
        _visitsBetween(weekDays.first, weekDays.last),
        // Hoy siempre hace falta: ahí está la visita en curso.
        if (!weekDays.contains(today)) _visitsBetween(today, today),
      ]);
      await planRefresh;
      if (loadId != _loadId) return;
      visits = {
        for (final visit in results.expand((visits) => visits)) visit.id: visit,
      }.values.toList();
      _loadedWeek = week;
      activeVisit = null;
      await _restoreActiveVisit();
    } on VisitException catch (error) {
      if (loadId == _loadId) errorMessage = error.message;
    } catch (_) {
      if (loadId == _loadId) {
        errorMessage = 'No fue posible cargar las visitas.';
      }
    }
    if (loadId != _loadId) return;
    isLoading = false;
    _notifyIfActive();
  }

  Future<List<MedicalVisit>> _visitsBetween(DateTime start, DateTime end) =>
      gateway.getVisits(accessToken: accessToken, start: start, end: end);

  Future<bool> startVisit(MedicalVisit visit) async {
    if (activeVisit != null ||
        isCapturingLocation ||
        !visit.canStart ||
        !visit.isOn(_currentDay())) {
      return false;
    }
    if (startBlock(visit) case final reason?) {
      errorMessage = reason;
      notifyListeners();
      return false;
    }
    isCapturingLocation = true;
    errorMessage = null;
    notifyListeners();
    try {
      final stored = await trackingStore.readPending(ownerId: userId);
      final pending = await _createPending(
        visit,
        stored?.visitId == visit.id ? stored : null,
      );
      final deviceIdentifier = await trackingStore.installationIdentifier();
      final session = await trackingGateway.startTracking(
        accessToken: accessToken,
        visitId: visit.id,
        sessionUuid: pending.sessionUuid,
        pointUuid: pending.checkInPointUuid,
        capturedAt: pending.startedAt,
        location: pending.startLocation,
        deviceIdentifier: deviceIdentifier,
      );
      activeVisit = ActiveVisit(
        visit: visit,
        startedAt: session.startedAt,
        startLocation: session.checkIn ?? pending.startLocation,
        sessionUuid: session.sessionUuid.isEmpty
            ? pending.sessionUuid
            : session.sessionUuid,
      );
      return true;
    } on LocationException catch (error) {
      errorMessage = error.message;
      return false;
    } on VisitException catch (error) {
      errorMessage = error.message;
      return false;
    } catch (_) {
      errorMessage = 'No fue posible iniciar el tracking de la visita.';
      return false;
    } finally {
      isCapturingLocation = false;
      notifyListeners();
    }
  }

  /// Lo que hay que mostrar para completar la visita en curso.
  Future<CompletionForm> loadCompletionForm() async {
    // El coordinador pudo cambiar el horario desde que se cargó la lista.
    await _refreshPlan();
    return trackingGateway.getCompletionForm(
      accessToken: accessToken,
      visitId: activeVisit!.visit.id,
    );
  }

  Future<VisitDetails> loadVisitDetails(MedicalVisit visit) => trackingGateway
      .getVisitDetails(accessToken: accessToken, visitId: visit.id);

  Future<SpecialEventDetails> loadEventDetails(MedicalVisit visit) =>
      trackingGateway.getEventDetails(
        accessToken: accessToken,
        visitId: visit.id,
      );

  /// Completa la visita en curso y cierra su marcación. Sin [evaluation] solo
  /// cierra la marcación: la visita ya se completó en Interactive Core.
  Future<VisitSummary?> finishVisit(VisitEvaluation? evaluation) async {
    final current = activeVisit;
    if (current == null || isCapturingLocation) return null;
    // El horario pudo terminar mientras se llenaba la evaluación.
    if (evaluation != null) {
      if (completionBlock case final reason?) {
        errorMessage = reason;
        notifyListeners();
        return null;
      }
    }
    return _capturing('No fue posible finalizar la visita.', () async {
      final checkOut = await _checkOut(current);
      TrackingSession? session;
      var closingComment = evaluation?.notes;
      try {
        if (evaluation == null) {
          session = await trackingGateway.finishTracking(
            accessToken: accessToken,
            visitId: current.visit.id,
            sessionUuid: checkOut.sessionUuid,
            pointUuid: checkOut.pointUuid,
            capturedAt: checkOut.capturedAt,
            location: checkOut.location,
            status: 'COMPLETED',
          );
        } else {
          await trackingGateway.completeVisit(
            accessToken: accessToken,
            visitId: current.visit.id,
            startedAt: current.startedAt,
            finishedAt: checkOut.capturedAt,
            checkOut: checkOut,
            evaluation: evaluation,
          );
        }
      } on VisitException {
        session = await _closedAs(current, 'COMPLETED');
        if (session == null) rethrow;
        // La cerró otro intento o Interactive Core: su comentario puede variar.
        closingComment = null;
      }
      final summary = VisitSummary(
        visit: current.visit,
        closingComment: closingComment,
        startedAt: session?.startedAt ?? current.startedAt,
        finishedAt: session?.finishedAt ?? checkOut.capturedAt,
        startLocation: session?.checkIn ?? current.startLocation,
        endLocation: session?.checkOut ?? checkOut.location,
      );
      activeVisit = null;
      visits = [
        for (final visit in visits)
          visit.id == current.visit.id
              ? visit.completedWith(
                  TrackingSummary(
                    sessionUuid: current.sessionUuid,
                    status: 'COMPLETED',
                    startedAtDevice: summary.startedAt,
                    finishedAtDevice: summary.finishedAt,
                  ),
                )
              : visit,
      ];
      await trackingStore.clearPending();
      // El avance del día se pone al día sin demorar el resumen.
      unawaited(_refreshPlan().whenComplete(_notifyIfActive));
      return summary;
    });
  }

  /// Reagenda una visita pendiente. Solo registra la ubicación de salida si
  /// la visita ya se había iniciado.
  Future<bool> rescheduleVisit(
    MedicalVisit visit,
    RescheduleRequest request,
  ) async {
    if (isCapturingLocation) return false;
    final current = activeVisit?.visit.id == visit.id ? activeVisit : null;
    final done = await _capturing(
      'No fue posible reagendar la visita.',
      () async {
        final checkOut = current == null ? null : await _checkOut(current);
        try {
          await trackingGateway.rescheduleVisit(
            accessToken: accessToken,
            visitId: visit.id,
            request: request,
            checkOut: checkOut,
          );
        } on VisitException {
          if (current == null ||
              await _closedAs(current, 'RESCHEDULED') == null) {
            rethrow;
          }
        }
        if (current != null) {
          activeVisit = null;
          await trackingStore.clearPending();
        }
        return true;
      },
    );
    return done ?? false;
  }

  /// Entrega el último error y lo quita de la pantalla: quien lo pide se
  /// encarga de mostrarlo.
  String? takeError() {
    final message = errorMessage;
    errorMessage = null;
    notifyListeners();
    return message;
  }

  Future<T?> _capturing<T>(String fallback, Future<T> Function() action) async {
    isCapturingLocation = true;
    errorMessage = null;
    notifyListeners();
    try {
      return await action();
    } on LocationException catch (error) {
      errorMessage = error.message;
    } on VisitException catch (error) {
      errorMessage = error.message;
    } catch (_) {
      errorMessage = fallback;
    } finally {
      isCapturingLocation = false;
      notifyListeners();
    }
    return null;
  }

  Future<TrackingCheckOut> _checkOut(ActiveVisit current) async {
    final location = await locationGateway.currentLocation();
    return TrackingCheckOut(
      sessionUuid: current.sessionUuid,
      pointUuid: const Uuid().v4(),
      capturedAt: now(),
      location: location,
    );
  }

  /// La respuesta pudo perderse después de guardar: si el servidor ya cerró
  /// la marcación con [status], la operación sí se hizo.
  Future<TrackingSession?> _closedAs(ActiveVisit current, String status) async {
    try {
      final session = await trackingGateway.getTracking(
        accessToken: accessToken,
        visitId: current.visit.id,
      );
      return session.status == status &&
              session.sessionUuid == current.sessionUuid
          ? session
          : null;
    } on VisitException {
      return null;
    }
  }

  /// Un reintento conserva los identificadores de [previous] para no duplicar
  /// la marcación, pero toma la hora y la ubicación actuales.
  Future<PendingTrackingSession> _createPending(
    MedicalVisit visit,
    PendingTrackingSession? previous,
  ) async {
    final location = await locationGateway.currentLocation();
    final pending = PendingTrackingSession(
      visitId: visit.id,
      sessionUuid: previous?.sessionUuid ?? const Uuid().v4(),
      checkInPointUuid: previous?.checkInPointUuid ?? const Uuid().v4(),
      startedAt: now(),
      startLocation: location,
    );
    await trackingStore.savePending(ownerId: userId, session: pending);
    return pending;
  }

  Future<void> _restoreActiveVisit() async {
    final pending = await trackingStore.readPending(ownerId: userId);
    final summaryVisit = _findVisit(
      (visit) =>
          visit.isOn(today) && (visit.trackingSummary?.isInProgress ?? false),
    );
    final visitId = pending?.visitId ?? summaryVisit?.id;
    if (visitId == null) return;
    final visit = _findVisit((visit) => visit.id == visitId);
    // Las de otros días no se marcan en la app, sin importar qué semana se vea.
    if (visit == null || !visit.isOn(today)) return;
    // Vencida o cancelada mientras estaba en curso: ya no se puede completar.
    if (!const {
      'pendiente',
      'completada',
    }.contains(visit.status.toLowerCase())) {
      if (pending != null) await trackingStore.clearPending();
      return;
    }

    try {
      final session = await trackingGateway.getTracking(
        accessToken: accessToken,
        visitId: visit.id,
      );
      if (!session.isInProgress) {
        if (pending != null) await trackingStore.clearPending();
        return;
      }
      final location = session.checkIn ?? pending?.startLocation;
      if (location == null) return;
      activeVisit = ActiveVisit(
        visit: visit,
        startedAt: session.startedAt,
        startLocation: location,
        sessionUuid: session.sessionUuid,
      );
    } on VisitException {
      if (pending == null || summaryVisit?.id != pending.visitId) return;
      activeVisit = ActiveVisit(
        visit: visit,
        startedAt: pending.startedAt,
        startLocation: pending.startLocation,
        sessionUuid: pending.sessionUuid,
      );
    }
  }

  MedicalVisit? _findVisit(bool Function(MedicalVisit visit) matches) {
    for (final visit in visits) {
      if (matches(visit)) return visit;
    }
    return null;
  }
}
