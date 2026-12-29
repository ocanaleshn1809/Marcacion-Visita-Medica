import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format_dates.dart';

/// Hoy y los próximos días. El punto indica que ese día tiene visitas.
class DaySelector extends StatelessWidget {
  const DaySelector({
    super.key,
    required this.days,
    required this.selected,
    required this.countOf,
    required this.onSelected,
  });

  final List<DateTime> days;
  final DateTime selected;
  final int Function(DateTime day) countOf;
  final ValueChanged<DateTime>? onSelected;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final (index, day) in days.indexed) ...[
          if (index > 0) const SizedBox(width: 6),
          Expanded(
            child: _DayButton(
              day: day,
              label: index == 0 ? 'Hoy' : formatWeekday(day),
              count: countOf(day),
              isSelected: day == selected,
              onTap: onSelected == null ? null : () => onSelected!(day),
            ),
          ),
        ],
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
