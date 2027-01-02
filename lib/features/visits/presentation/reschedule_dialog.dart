import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format_dates.dart';
import '../../../core/widgets/common.dart';
import '../domain/medical_visit.dart';
import '../domain/tracking_models.dart';
import '../domain/visit_limits.dart';
import 'visit_controller.dart';

/// Nueva fecha para una visita pendiente, iniciada o no. Devuelve la fecha
/// cuando quedó reagendada.
class RescheduleDialog extends StatefulWidget {
  const RescheduleDialog({
    super.key,
    required this.controller,
    required this.visit,
  });

  final VisitController controller;

  final MedicalVisit visit;

  @override
  State<RescheduleDialog> createState() => _RescheduleDialogState();
}

class _RescheduleDialogState extends State<RescheduleDialog> {
  final _reasonController = TextEditingController();
  late DateTime _date;
  late TimeOfDay _time;
  int _durationMinutes = 30;
  bool _isSaving = false;
  String? _submitError;
  final _errorKey = GlobalKey();
  String? _reasonError;
  String? _dateError;
  String? _timeError;

  VisitLimits get _limits => widget.controller.limits;

  @override
  void initState() {
    super.initState();
    final base = (widget.visit.plannedStart ?? widget.controller.now())
        .toLocal();
    // Propone el siguiente día laboral, nunca antes de mañana.
    final now = widget.controller.now();
    final from = base.isAfter(now) ? base : now;
    _date = DateTime(from.year, from.month, from.day + 1);
    while (!_limits.isWorkDay(_date)) {
      _date = DateTime(_date.year, _date.month, _date.day + 1);
    }
    final plannedDuration = widget.visit.plannedEnd?.difference(base).inMinutes;
    if (plannedDuration != null && plannedDuration > 0) {
      _durationMinutes = plannedDuration;
    }
    _time = _suggestedTime(base);
  }

  /// La hora que ya tenía, o la más cercana que quepa en su horario.
  TimeOfDay _suggestedTime(DateTime base) {
    var minutes = base.hour * 60 + base.minute;
    final first = _limits.startMinute;
    final last = _limits.endMinute;
    if (first != null && last != null) {
      final latest = last - _durationMinutes;
      if (minutes > latest) minutes = latest;
      if (minutes < first) minutes = first;
    }
    return TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  DateTime get _plannedStart =>
      DateTime(_date.year, _date.month, _date.day, _time.hour, _time.minute);

  DateTime get _plannedEnd =>
      _plannedStart.add(Duration(minutes: _durationMinutes));

  String? get _hoursError => _limits.allowsHours(_plannedStart, _plannedEnd)
      ? null
      : 'La visita sería de ${formatTime(_plannedStart)} a '
            '${formatTime(_plannedEnd)}. Tu horario es de '
            '${_limits.hoursLabel}.';

  Future<void> _pickDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: widget.controller.now(),
      lastDate: widget.controller.now().add(const Duration(days: 365)),
      selectableDayPredicate: _limits.isWorkDay,
      confirmText: 'Aceptar',
    );
    if (selected == null || !mounted) return;
    setState(() {
      _date = selected;
      _dateError = null;
    });
  }

  Future<void> _pickTime() async {
    final selected = await showTimePicker(
      context: context,
      initialTime: _time,
      confirmText: 'Aceptar',
    );
    if (selected == null || !mounted) return;
    setState(() {
      _time = selected;
      _dateError = null;
      _timeError = _hoursError;
    });
  }

  Future<void> _submit() async {
    final reason = _reasonController.text.trim();
    final start = _plannedStart;
    final reasonError = reason.isEmpty
        ? 'Escribe el motivo del reagendamiento.'
        : null;
    final dateError = start.isAfter(widget.controller.now())
        ? null
        : 'La nueva fecha debe estar en el futuro.';
    final timeError = _hoursError;
    if (reasonError != null || dateError != null || timeError != null) {
      setState(() {
        _reasonError = reasonError;
        _dateError = dateError;
        _timeError = timeError;
      });
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _isSaving = true;
      _submitError = null;
    });
    final success = await widget.controller.rescheduleVisit(
      widget.visit,
      RescheduleRequest(
        reason: reason,
        plannedStart: start,
        plannedEnd: _plannedEnd,
      ),
    );
    if (!mounted) return;
    if (success) {
      Navigator.pop(context, start);
      return;
    }
    setState(() {
      _isSaving = false;
      _submitError =
          widget.controller.takeError() ??
          'No fue posible reagendar la visita.';
    });
    showNotice(_errorKey);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isSaving,
      child: AlertDialog(
        title: const Text('Reagendar visita'),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_submitError case final message?) ...[
                  ErrorNotice(key: _errorKey, message: message),
                  const SizedBox(height: 16),
                ],
                InsetPanel(
                  children: [
                    InfoField(
                      icon: Icons.person_outline_rounded,
                      label: 'Médico',
                      value: widget.visit.doctorName,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                MergeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const FieldLabel('Motivo'),
                      TextField(
                        controller: _reasonController,
                        maxLines: 3,
                        maxLength: 300,
                        enabled: !_isSaving,
                        textCapitalization: TextCapitalization.sentences,
                        onChanged: (_) {
                          if (_reasonError != null) {
                            setState(() => _reasonError = null);
                          }
                        },
                        decoration: InputDecoration(
                          counterText: '',
                          hintText: 'Ej. El médico solicitó otro horario',
                          errorText: _reasonError,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _PickerField(
                  label: 'Fecha',
                  value: formatWeekdayDate(_date),
                  icon: Icons.calendar_today_outlined,
                  helperText: switch (_limits.daysLabel) {
                    final days? => 'Tus días de visita: $days',
                    _ => null,
                  },
                  errorText: _dateError,
                  onTap: _isSaving ? null : _pickDate,
                ),
                const SizedBox(height: 16),
                _PickerField(
                  label: 'Hora de inicio',
                  value: formatTime(_plannedStart),
                  icon: Icons.schedule_outlined,
                  helperText: switch (_limits.hoursLabel) {
                    final hours? => 'Tu horario: $hours',
                    _ => null,
                  },
                  errorText: _timeError,
                  onTap: _isSaving ? null : _pickTime,
                ),
                const SizedBox(height: 16),
                const FieldLabel('Duración'),
                DropdownButtonFormField<int>(
                  initialValue: _durationMinutes,
                  isExpanded: true,
                  items: ({15, 30, 45, 60, _durationMinutes}.toList()..sort())
                      .map(
                        (minutes) => DropdownMenuItem(
                          value: minutes,
                          child: Text('$minutes minutos'),
                        ),
                      )
                      .toList(),
                  onChanged: _isSaving
                      ? null
                      : (value) => setState(() {
                          _durationMinutes = value!;
                          _timeError = _hoursError;
                        }),
                ),
              ],
            ),
          ),
        ),
        actions: [
          DialogActions(
            confirmLabel: 'Reagendar',
            busyLabel: 'Reagendando…',
            busy: _isSaving,
            onConfirm: _submit,
          ),
        ],
      ),
    );
  }
}

/// Campo que abre un selector: se ve igual que los demás campos.
class _PickerField extends StatelessWidget {
  const _PickerField({
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
    this.helperText,
    this.errorText,
  });

  final String label;
  final String value;
  final IconData icon;
  final VoidCallback? onTap;
  final String? helperText;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FieldLabel(label),
            InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(AppRadius.control),
              child: InputDecorator(
                decoration: InputDecoration(
                  suffixIcon: Icon(icon, size: 20),
                  helperText: helperText,
                  helperMaxLines: 2,
                  errorText: errorText,
                  errorMaxLines: 3,
                ),
                child: Text(value, style: const TextStyle(fontSize: 16)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
