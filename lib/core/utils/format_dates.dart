/// Formatos de fecha comunes, iguales a los de Interactive Core
/// («29 dic 2026», 24 horas).
const _months = [
  'ene', 'feb', 'mar', 'abr', 'may', 'jun', //
  'jul', 'ago', 'sep', 'oct', 'nov', 'dic',
];
const _weekdays = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];
const _fullWeekdays = [
  'Lunes', 'Martes', 'Miércoles', 'Jueves', //
  'Viernes', 'Sábado', 'Domingo',
];

String formatDate(DateTime value) {
  final local = value.toLocal();
  return '${local.day} ${_months[local.month - 1]} ${local.year}';
}

/// [index] 0 = lunes … 6 = domingo.
String weekdayName(int index) => _weekdays[index];

String formatWeekday(DateTime value) =>
    weekdayName(value.toLocal().weekday - 1);

String formatWeekdayDate(DateTime value) =>
    '${formatWeekday(value)} ${formatDate(value)}';

/// «Martes, 29 dic 2026»: para destacar el día de hoy.
String formatFullWeekdayDate(DateTime value) =>
    '${_fullWeekdays[value.toLocal().weekday - 1]}, ${formatDate(value)}';

/// «28 dic – 3 ene 2027».
String formatWeek(DateTime start, DateTime end) =>
    '${start.day} ${_months[start.month - 1]} – ${formatDate(end)}';

String formatTime(DateTime value) {
  final local = value.toLocal();
  return '${local.hour.toString().padLeft(2, '0')}:'
      '${local.minute.toString().padLeft(2, '0')}';
}

String formatDateTime(DateTime value) =>
    '${formatDate(value)}, ${formatTime(value)}';

String formatDuration(Duration value) {
  final minutes = value.inMinutes;
  if (minutes < 1) return 'Menos de 1 min';
  if (minutes < 60) return '$minutes min';
  final rest = minutes % 60;
  return rest == 0 ? '${minutes ~/ 60} h' : '${minutes ~/ 60} h $rest min';
}
