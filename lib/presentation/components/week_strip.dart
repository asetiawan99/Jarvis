import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/clock.dart';
import '../format/id_format.dart';
import '../theme/tokens.dart';

/// Strip minggu Senin–Minggu (UI-01). Menggulir mendatar bila teks diperbesar.
class WeekStrip extends StatelessWidget {
  const WeekStrip({
    required this.selected,
    required this.today,
    required this.onSelected,
    super.key,
  });

  final DateTime selected;
  final DateTime today;
  final ValueChanged<DateTime> onSelected;

  @override
  Widget build(BuildContext context) {
    final monday = startOfWeek(selected);
    final days = [
      for (var i = 0; i < 7; i++)
        DateTime(monday.year, monday.month, monday.day + i),
    ];
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return LayoutBuilder(
      builder: (context, c) {
        const gap = 6.0;
        final fitWidth = (c.maxWidth - gap * 6) / 7;
        final cellWidth = math.max(fitWidth, 44 * scale);
        final scrolls = cellWidth > fitWidth + 0.5;
        final row = Row(
          children: [
            for (var i = 0; i < days.length; i++) ...[
              if (i > 0) const SizedBox(width: gap),
              SizedBox(
                width: cellWidth,
                child: _DayCell(
                  day: days[i],
                  selected: isSameDay(days[i], selected),
                  isToday: isSameDay(days[i], today),
                  onTap: () => onSelected(days[i]),
                ),
              ),
            ],
          ],
        );
        return scrolls
            ? SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: row,
              )
            : row;
      },
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.selected,
    required this.isToday,
    required this.onTap,
  });

  final DateTime day;
  final bool selected;
  final bool isToday;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final fg = selected ? Colors.white : AppColors.text;
    return Semantics(
      button: true,
      selected: selected,
      label: '${IdFormat.fullDate(day)}${isToday ? ', hari ini' : ''}',
      excludeSemantics: true,
      child: Material(
        color: selected ? AppColors.primary : AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 60),
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: isToday && !selected
                ? BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.primary, width: 1.5),
                  )
                : null,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  IdFormat.dayShort(day),
                  style: text.labelSmall?.copyWith(color: fg),
                ),
                const SizedBox(height: 2),
                Text(
                  '${day.day}',
                  style: text.titleMedium?.copyWith(
                    color: fg,
                    fontWeight: FontWeight.w700,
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
