import 'package:flutter/material.dart';

import '../../domain/clock.dart';
import '../../domain/models.dart';
import '../format/id_format.dart';
import '../theme/tokens.dart';

/// Kalender bulan (UI-03) dengan penanda kategori per tanggal.
/// Penanda hanya titik; nama kategori tampil di daftar dan label aksesibilitas.
class MonthCalendar extends StatelessWidget {
  const MonthCalendar({
    required this.month,
    required this.selected,
    required this.today,
    required this.markers,
    required this.onSelected,
    required this.onMonthChanged,
    super.key,
  });

  final DateTime month;
  final DateTime selected;
  final DateTime today;

  /// Kategori kegiatan aktif per tanggal (kunci: tanggal tanpa jam).
  final Map<DateTime, Set<Category>> markers;
  final ValueChanged<DateTime> onSelected;
  final ValueChanged<DateTime> onMonthChanged;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final first = DateTime(month.year, month.month);
    final leading = first.weekday - DateTime.monday;
    final count = daysInMonth(month.year, month.month);
    final cells = <DateTime?>[
      for (var i = 0; i < leading; i++) null,
      for (var d = 1; d <= count; d++) DateTime(month.year, month.month, d),
    ];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.cardLarge),
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Bulan sebelumnya',
                onPressed: () =>
                    onMonthChanged(DateTime(month.year, month.month - 1)),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    IdFormat.monthYear(month),
                    textAlign: TextAlign.center,
                    style: text.titleMedium,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Bulan berikutnya',
                onPressed: () =>
                    onMonthChanged(DateTime(month.year, month.month + 1)),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ExcludeSemantics(
            child: Row(
              children: [
                for (final name in weekdayShortNames)
                  Expanded(
                    child: Text(
                      name,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.clip,
                      style: text.labelSmall?.copyWith(
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          for (var r = 0; r < cells.length ~/ 7; r++)
            Row(
              children: [
                for (var c = 0; c < 7; c++)
                  Expanded(child: _cell(context, cells[r * 7 + c])),
              ],
            ),
        ],
      ),
    );
  }

  Widget _cell(BuildContext context, DateTime? day) {
    if (day == null) return const SizedBox(height: kMinTouch);
    final text = Theme.of(context).textTheme;
    final isSelected = isSameDay(day, selected);
    final isToday = isSameDay(day, today);
    final cats = markers[day] ?? const <Category>{};
    final catNames = cats.map((c) => c.label).join(', ');
    return Semantics(
      button: true,
      selected: isSelected,
      label:
          '${IdFormat.fullDate(day)}${isToday ? ', hari ini' : ''}'
          '${cats.isEmpty ? '' : ', ada kegiatan: $catNames'}',
      excludeSemantics: true,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => onSelected(day),
        child: SizedBox(
          height: kMinTouch,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.primary : null,
                  shape: BoxShape.circle,
                  border: isToday && !isSelected
                      ? Border.all(color: AppColors.primary, width: 1.5)
                      : null,
                ),
                child: FittedBox(
                  child: Text(
                    '${day.day}',
                    style: text.bodyMedium?.copyWith(
                      color: isSelected ? Colors.white : AppColors.text,
                      fontWeight: isSelected || isToday
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ),
              ),
              SizedBox(
                height: 8,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final cat in Category.values)
                      if (cats.contains(cat))
                        Container(
                          width: 5,
                          height: 5,
                          margin: const EdgeInsets.symmetric(horizontal: 1),
                          decoration: BoxDecoration(
                            color: CategoryStyle.of(cat).dot,
                            shape: BoxShape.circle,
                          ),
                        ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
