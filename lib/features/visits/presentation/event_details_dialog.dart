import 'package:flutter/material.dart';

import '../../../core/utils/format_dates.dart';
import '../../../core/widgets/common.dart';
import '../data/visit_api.dart';
import '../domain/medical_visit.dart';
import '../domain/special_event.dart';
import 'visit_controller.dart';
import 'visit_schedule.dart';

/// Detalles de un evento especial. Solo se consultan.
class EventDetailsDialog extends StatefulWidget {
  const EventDetailsDialog({
    super.key,
    required this.controller,
    required this.visit,
  });

  final VisitController controller;
  final MedicalVisit visit;

  @override
  State<EventDetailsDialog> createState() => _EventDetailsDialogState();
}

class _EventDetailsDialogState extends State<EventDetailsDialog> {
  SpecialEventDetails? _details;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    SpecialEventDetails? details;
    String? error;
    try {
      details = await widget.controller.loadEventDetails(widget.visit);
    } on VisitException catch (exception) {
      error = exception.message;
    } catch (_) {
      error = 'No se pudieron cargar los detalles del evento.';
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

  @override
  Widget build(BuildContext context) {
    final visit = widget.visit;
    final details = _details;
    return AlertDialog(
      title: Text(visit.doctorName),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              InsetPanel(
                children: [
                  InfoField(
                    label: 'Tipo de evento',
                    value: visit.event?.typeName,
                  ),
                  InfoField(label: 'Estado', value: visit.status),
                  if (visit.isMultiDay) ...[
                    InfoField(
                      label: 'Desde',
                      value: formatDateTime(visit.plannedStart!),
                    ),
                    InfoField(
                      label: 'Hasta',
                      value: formatDateTime(visit.plannedEnd!),
                    ),
                  ] else ...[
                    InfoField(
                      label: 'Fecha',
                      value: visit.plannedStart == null
                          ? null
                          : formatFullWeekdayDate(visit.plannedStart!),
                    ),
                    InfoField(label: 'Horario', value: plannedRange(visit)),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              if (_loadError case final message?)
                ErrorNotice(message: message, onAction: _retry)
              else if (details == null)
                const LoadingLine('Cargando detalles…')
              else
                InsetPanel(
                  children: [
                    InfoField(
                      label: 'Cuenta para el KPI',
                      value: details.appliesToKpi ? 'Sí' : 'No',
                    ),
                    if (details.ballotDescription case final description?)
                      InfoField(
                        label: 'Descripción de la boleta',
                        value: description,
                      ),
                    if (details.attachment case final attachment?)
                      InfoField(label: 'Archivo adjunto', value: attachment),
                    InfoField(
                      label: 'Notas',
                      value: details.notes ?? 'Sin notas',
                    ),
                  ],
                ),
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
}
