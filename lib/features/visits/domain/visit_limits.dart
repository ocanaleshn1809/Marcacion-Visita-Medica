import '../../../core/utils/format_dates.dart';

/// Horario de visitas y días laborales que su coordinador le configuró al
/// visitador. El servidor aplica las mismas reglas al guardar.
class VisitLimits {
  const VisitLimits({this.startMinute, this.endMinute, this.workDays});

  /// [visitHours] y [config] como los entrega el servidor. Sin horario no hay
  /// límite de horas; con la configuración inactiva no hay límite de días.
  factory VisitLimits.fromJson({
    required Map<String, dynamic> visitHours,
    required Map<String, dynamic> config,
  }) {
    final start = _minutes(visitHours['start']);
    final end = _minutes(visitHours['end']);
    final hasHours = start != null && end != null && end > start;
    final days = config['is_active'] == true && config['work_days'] is List
        ? (config['work_days'] as List).whereType<int>().toSet()
        : const <int>{};
    return VisitLimits(
      startMinute: hasHours ? start : null,
      endMinute: hasHours ? end : null,
      workDays: days.isEmpty ? null : days,
    );
  }

  /// Minutos desde las 00:00; los dos o ninguno.
  final int? startMinute;
  final int? endMinute;

  /// 0 = lunes … 6 = domingo; null si no hay límite.
  final Set<int>? workDays;

  bool isWorkDay(DateTime day) =>
      workDays?.contains(day.toLocal().weekday - 1) ?? true;

  /// Si todo el rango cae dentro del horario, en un mismo día.
  bool allowsHours(DateTime start, [DateTime? end]) {
    final from = startMinute;
    final to = endMinute;
    if (from == null || to == null) return true;
    final first = start.toLocal();
    final last = (end ?? start).toLocal();
    final midnight = DateTime(first.year, first.month, first.day);
    return !first.isBefore(midnight.add(Duration(minutes: from))) &&
        !last.isAfter(midnight.add(Duration(minutes: to)));
  }

  /// «08:00 a 21:00», o null si no hay límite.
  String? get hoursLabel => startMinute == null || endMinute == null
      ? null
      : '${_clock(startMinute!)} a ${_clock(endMinute!)}';

  String? get endLabel => endMinute == null ? null : _clock(endMinute!);

  /// «lun a vie» o «lun, mié y vie», o null si no hay límite.
  String? get daysLabel {
    final days = workDays?.toList()?..sort();
    if (days == null) return null;
    final names = [for (final day in days) weekdayName(day)];
    if (names.length == 1) return names.single;
    if (names.length > 2 && days.last - days.first == days.length - 1) {
      return '${names.first} a ${names.last}';
    }
    return '${names.take(names.length - 1).join(', ')} y ${names.last}';
  }

  static int? _minutes(dynamic value) {
    final match = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch('$value');
    if (match == null) return null;
    return int.parse(match[1]!) * 60 + int.parse(match[2]!);
  }

  static String _clock(int minutes) =>
      '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
      '${(minutes % 60).toString().padLeft(2, '0')}';
}
