import '../../../core/utils/format_dates.dart';
import '../domain/medical_visit.dart';

/// «09:00 – 09:30», o las fechas si dura varios días.
String plannedRange(MedicalVisit visit) {
  final start = visit.plannedStart;
  final end = visit.plannedEnd;
  if (start == null) return 'Horario pendiente';
  if (end == null) return formatTime(start);
  if (visit.isMultiDay) return '${formatDate(start)} – ${formatDate(end)}';
  return '${formatTime(start)} – ${formatTime(end)}';
}
