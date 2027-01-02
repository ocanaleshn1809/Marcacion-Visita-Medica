import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/flow_entrance.dart';
import '../../../core/utils/format_dates.dart';

/// Semana del día elegido, con botones para ir a cualquier otra fecha. El punto
/// indica que ese día tiene visitas.
class DaySelector extends StatelessWidget {
  const DaySelector({
    super.key,
    required this.days,
    required this.today,
    required this.selected,
    required this.countOf,
    required this.onSelected,
    required this.onMoveWeek,
  });

  final List<DateTime> days;
  final DateTime today;
  final DateTime selected;
  final int Function(DateTime day) countOf;
  final ValueChanged<DateTime>? onSelected;

  /// -1 para la semana anterior, 1 para la siguiente.
  final ValueChanged<int>? onMoveWeek;

  Future<void> _pickDate(BuildContext context) async {
    final date = await showDatePicker(
      context: context,
      initialDate: selected,
      currentDate: today,
      firstDate: DateTime(2020),
      lastDate: DateTime(today.year + 5, 12, 31),
      confirmText: 'Aceptar',
    );
    if (date != null && context.mounted) onSelected?.call(date);
  }

  @override
  Widget build(BuildContext context) {
    final select = onSelected;
    final move = onMoveWeek;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: select == null ? null : () => _pickDate(context),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                  ),
                  icon: const Icon(Icons.calendar_month_outlined, size: 20),
                  label: Text(
                    formatWeek(days.first, days.last),
                    semanticsLabel:
                        'Elegir fecha. Semana del '
                        '${formatWeek(days.first, days.last)}',
                  ),
                ),
              ),
            ),
            if (selected != today)
              TextButton(
                onPressed: select == null ? null : () => select(today),
                child: const Text('Ir a hoy'),
              ),
            IconButton(
              tooltip: 'Semana anterior',
              onPressed: move == null ? null : () => move(-1),
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            IconButton(
              tooltip: 'Semana siguiente',
              onPressed: move == null ? null : () => move(1),
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
        const SizedBox(height: 4),
        FlowEntrance(
          key: ValueKey(days.first),
          child: Row(
            children: [
              for (final (index, day) in days.indexed) ...[
                if (index > 0) const SizedBox(width: 6),
                Expanded(
                  child: _DayButton(
                    day: day,
                    label: day == today ? 'Hoy' : formatWeekday(day),
                    count: countOf(day),
                    isSelected: day == selected,
                    onTap: select == null ? null : () => select(day),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _DayButton extends StatelessWidget {
  const _DayButton({
    required this.day,
    required this.label,
    required this.count,
    required this.isSelected,
    required this.onTap,
  });

  final DateTime day;
  final String label;
  final int count;
  final bool isSelected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final ink = isSelected ? AppColors.onBrand : colors.textPrimary;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.control),
      side: BorderSide(color: isSelected ? colors.brand : colors.controlBorder),
    );
    return Semantics(
      button: true,
      selected: isSelected,
      label:
          '${formatFullWeekdayDate(day)}, '
          '${count == 1 ? '1 visita' : '$count visitas'}',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        animationDuration: AppMotion.of(context, AppMotion.quick),
        color: isSelected ? colors.brand : colors.surface,
        shape: shape,
        child: InkWell(
          onTap: onTap,
          customBorder: shape,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              children: [
                Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    color: isSelected ? ink : colors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  '${day.day}',
                  style: TextStyle(
                    color: ink,
                    fontSize: 17,
                    height: 1.25,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                SizedBox.square(
                  dimension: 5,
                  child: count == 0
                      ? null
                      : DecoratedBox(
                          decoration: BoxDecoration(
                            color: isSelected ? ink : colors.brandInk,
                            shape: BoxShape.circle,
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
