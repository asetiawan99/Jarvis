import 'package:flutter/material.dart';

import '../../domain/clock.dart';
import '../../domain/models.dart';
import '../format/id_format.dart';
import '../theme/tokens.dart';

/// Kalender bulan (UI-03) dengan penanda kategori per tanggal.
/// Penanda hanya titik; nama kategori tampil di daftar dan label aksesibilitas.
///
/// Geser ke kiri/kanan di bagian mana pun pada kalender untuk pindah bulan
/// (keputusan pengguna 29 Nov 2026); tombol panah tetap ada untuk
/// aksesibilitas.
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

  /// Kategori setiap kegiatan per tanggal, urut jam (kunci: tanggal tanpa
  /// jam). Satu titik per kegiatan (permintaan pemilik produk 4 Des 2026).
  final Map<DateTime, List<Category>> markers;

  /// Titik terbanyak per tanggal; lebihnya ditandai "+".
  static const int maxDots = 3;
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

    return _MonthSwipe(
      onPrevious: () => onMonthChanged(DateTime(month.year, month.month - 1)),
      onNext: () => onMonthChanged(DateTime(month.year, month.month + 1)),
      child: Container(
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
      ),
    );
  }

  Widget _cell(BuildContext context, DateTime? day) {
    if (day == null) return const SizedBox(height: kMinTouch);
    final text = Theme.of(context).textTheme;
    final isSelected = isSameDay(day, selected);
    final isToday = isSameDay(day, today);
    final cats = markers[day] ?? const <Category>[];
    final catNames = cats.map((c) => c.label).toSet().join(', ');
    final count = cats.length;
    return Semantics(
      button: true,
      selected: isSelected,
      label:
          '${IdFormat.fullDate(day)}${isToday ? ', hari ini' : ''}'
          '${cats.isEmpty ? '' : ', $count kegiatan: $catNames'}',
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
                height: 9,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Satu titik per kegiatan, warna kategorinya.
                    for (final cat in cats.take(maxDots))
                      Container(
                        width: 6,
                        height: 6,
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        decoration: BoxDecoration(
                          color: CategoryStyle.of(cat).dot,
                          shape: BoxShape.circle,
                        ),
                      ),
                    if (count > maxDots)
                      Text(
                        '+',
                        style: TextStyle(
                          fontSize: 10,
                          height: 0.9,
                          fontWeight: FontWeight.w700,
                          color: isSelected
                              ? Colors.white
                              : AppColors.textMuted,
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

/// Mengenali geser horizontal di seluruh area kalender. Ketuk tanggal tetap
/// diteruskan ke sel; geser vertikal tetap menggulir halaman.
class _MonthSwipe extends StatefulWidget {
  const _MonthSwipe({
    required this.onPrevious,
    required this.onNext,
    required this.child,
  });

  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final Widget child;

  /// Jarak minimum (px) atau kecepatan minimum (px/dtk) agar dihitung geser.
  static const double minDistance = 48;
  static const double minVelocity = 300;

  @override
  State<_MonthSwipe> createState() => _MonthSwipeState();
}

class _MonthSwipeState extends State<_MonthSwipe> {
  double _dx = 0;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const Key('month-swipe'),
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: (_) => _dx = 0,
      onHorizontalDragUpdate: (d) => _dx += d.delta.dx,
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        final toNext =
            _dx <= -_MonthSwipe.minDistance || v <= -_MonthSwipe.minVelocity;
        final toPrevious =
            _dx >= _MonthSwipe.minDistance || v >= _MonthSwipe.minVelocity;
        _dx = 0;
        if (toNext && !toPrevious) {
          widget.onNext();
        } else if (toPrevious && !toNext) {
          widget.onPrevious();
        }
      },
      child: widget.child,
    );
  }
}
