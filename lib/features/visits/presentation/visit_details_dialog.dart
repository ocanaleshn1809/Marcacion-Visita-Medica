import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/flow_entrance.dart';
import '../../../core/utils/format_dates.dart';
import '../../../core/widgets/common.dart';
import '../data/visit_api.dart';
import '../domain/medical_visit.dart';
import '../domain/visit_details.dart';
import 'doctor_change_notice.dart';
import 'visit_controller.dart';
import 'visit_schedule.dart';

/// Datos para contactar al médico y llegar a la clínica.
class VisitDetailsDialog extends StatefulWidget {
  const VisitDetailsDialog({
    super.key,
    required this.controller,
    required this.visit,
  });

  final VisitController controller;
  final MedicalVisit visit;

  @override
  State<VisitDetailsDialog> createState() => _VisitDetailsDialogState();
}

class _VisitDetailsDialogState extends State<VisitDetailsDialog> {
  VisitDetails? _details;
  String? _loadError;
  String? _openError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    VisitDetails? details;
    String? error;
    try {
      details = await widget.controller.loadVisitDetails(widget.visit);
    } on VisitException catch (exception) {
      error = exception.message;
    } catch (_) {
      error = 'No se pudieron cargar los datos de contacto.';
    }
    if (!mounted) return;
    setState(() {
      _details = details;
      _loadError = error;
    });
  }

  void _retry() {
    setState(() => _loadError = null);
    _load();
  }

  Future<void> _open(Uri uri, String failure) async {
    setState(() => _openError = null);
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // Sin una app que lo abra se avisa igual que si la rechaza.
    }
    if (!mounted || opened) return;
    setState(() => _openError = failure);
  }

  @override
  Widget build(BuildContext context) {
    final visit = widget.visit;
    final details = _details;
    final change = details?.doctorChange ?? visit.doctorChange;
    return AlertDialog(
      title: Text(visit.doctorName),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (change != null) ...[
                DoctorChangeNotice(change, showAuthor: true),
                const SizedBox(height: 10),
              ],
              InsetPanel(
                children: [
                  InfoField(
                    icon: Icons.monitor_heart_outlined,
                    label: 'Estado',
                    value: visit.status,
                  ),
                  if (details?.completionSource case final source?)
                    InfoField(
                      label: 'Completada desde',
                      value: source.label,
                      icon: source == CompletionSource.app
                          ? Icons.smartphone_rounded
                          : Icons.desktop_windows_outlined,
                    ),
                ],
              ),
              const SizedBox(height: 10),
              if (_loadError case final message?)
                ErrorNotice(message: message, onAction: _retry)
              else if (details == null)
                const LoadingLine('Cargando datos de contacto…')
              else
                FlowEntrance(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: _contact(details),
                  ),
                ),
              const SizedBox(height: 14),
              InsetPanel(
                children: [
                  InfoField(
                    icon: Icons.calendar_today_outlined,
                    label: 'Fecha',
                    value: visit.plannedStart == null
                        ? null
                        : formatFullWeekdayDate(visit.plannedStart!),
                  ),
                  InfoField(
                    icon: Icons.schedule_rounded,
                    label: 'Horario',
                    value: plannedRange(visit),
                  ),
                  InfoField(
                    icon: Icons.medical_services_outlined,
                    label: 'Especialidad',
                    value: visit.specialtyName ?? details?.specialtyName,
                  ),
                ],
              ),
              if (details?.notes case final notes?) ...[
                const SizedBox(height: 10),
                InsetPanel(
                  children: [
                    InfoField(
                      icon: Icons.sticky_note_2_outlined,
                      label: visit.status.toLowerCase() == 'completada'
                          ? 'Comentario de cierre'
                          : 'Notas',
                      value: notes,
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cerrar'),
        ),
      ],
    );
  }

  List<Widget> _contact(VisitDetails details) => [
    InsetPanel(
      children: [
        InfoField(
          icon: Icons.call_outlined,
          label: 'Teléfono del médico',
          value: details.phone ?? 'Sin registrar',
          selectable: details.phone != null,
        ),
        InfoField(
          icon: Icons.support_agent_rounded,
          label: details.secretaries.length > 1 ? 'Secretarias' : 'Secretaria',
          value: details.secretaries.isEmpty
              ? 'Sin registrar'
              : details.secretaries.join('\n'),
        ),
        InfoField(
          icon: Icons.local_hospital_outlined,
          label: 'Clínica',
          value: details.clinicName ?? 'Sin registrar',
        ),
        InfoField(
          icon: Icons.place_outlined,
          label: 'Dirección',
          value: details.clinicAddress ?? 'Sin registrar',
          selectable: details.clinicAddress != null,
        ),
      ],
    ),
    if (_openError case final message?) ...[
      const SizedBox(height: 10),
      ErrorNotice(message: message),
    ],
    if (details.callUri case final uri?) ...[
      const SizedBox(height: 14),
      PrimaryButton(
        label: 'Llamar al médico',
        icon: Icons.call_outlined,
        onPressed: () => _open(uri, 'No se pudo abrir el teléfono.'),
      ),
    ],
    if (details.mapUri case final uri?) ...[
      const SizedBox(height: 10),
      OutlinedButton.icon(
        onPressed: () => _open(uri, 'No se pudo abrir el mapa.'),
        icon: const Icon(Icons.map_outlined, size: 20),
        label: const Text('Buscar clínica en el mapa'),
      ),
    ],
  ];
}
