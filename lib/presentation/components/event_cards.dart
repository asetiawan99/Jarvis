import 'package:flutter/material.dart';

import '../../domain/clock.dart';
import '../../domain/models.dart';
import '../format/id_format.dart';
import '../theme/tokens.dart';
import 'chips.dart';

/// Kartu kuning "Kegiatan berikutnya" (UI-01).
class NextEventCard extends StatelessWidget {
  const NextEventCard({
    required this.occurrence,
    required this.now,
    required this.onDone,
    required this.onSnooze,
    required this.onOpen,
    super.key,
  });

  final Occurrence occurrence;
  final DateTime now;
  final VoidCallback onDone;
  final VoidCallback onSnooze;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final o = occurrence;
    return Material(
      color: AppColors.highlight,
      borderRadius: BorderRadius.circular(AppRadius.cardLarge),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Semantics(
                      label:
                          'Kegiatan berikutnya: ${o.title}, '
                          '${IdFormat.relativeDay(o.start, now)}, '
                          'jam ${IdFormat.time(o.start)}, '
                          'kategori ${o.category.label}',
                      excludeSemantics: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Kegiatan berikutnya', style: text.titleSmall),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            IdFormat.time(o.start),
                            style: text.displaySmall,
                          ),
                          Text(o.title, style: text.titleLarge),
                          if (!isSameDay(o.start, now))
                            Text(
                              IdFormat.relativeDay(o.start, now),
                              style: text.bodyMedium,
                            ),
                          const SizedBox(height: AppSpacing.sm),
                          CategoryChip(o.category),
                        ],
                      ),
                    ),
                  ),
                  const ExcludeSemantics(
                    child: Padding(
                      padding: EdgeInsets.only(left: 8, top: 8),
                      child: _CalendarArt(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.sm,
                children: [
                  FilledButton.icon(
                    key: const Key('next-done'),
                    onPressed: onDone,
                    icon: const Icon(Icons.check),
                    label: const Text('Selesai'),
                  ),
                  OutlinedButton.icon(
                    key: const Key('next-snooze'),
                    onPressed: onSnooze,
                    style: OutlinedButton.styleFrom(
                      backgroundColor: AppColors.surface,
                    ),
                    icon: const Icon(Icons.alarm),
                    label: const Text('Tunda'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CalendarArt extends StatelessWidget {
  const _CalendarArt();

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -0.12,
      child: Container(
        width: 64,
        height: 64,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          boxShadow: AppShadows.soft,
        ),
        child: Column(
          children: [
            Container(
              height: 16,
              decoration: const BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
              ),
            ),
            const Expanded(
              child: Icon(
                Icons.check_rounded,
                color: AppColors.primary,
                size: 30,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Baris agenda: jam | judul + kategori (UI-01, UI-03).
class AgendaRow extends StatelessWidget {
  const AgendaRow({
    required this.occurrence,
    required this.now,
    required this.onTap,
    this.showCategory = true,
    super.key,
  });

  final Occurrence occurrence;
  final DateTime now;
  final VoidCallback onTap;
  final bool showCategory;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final o = occurrence;
    final style = CategoryStyle.of(o.category);
    final done = o.isDone;
    final overdue = o.isOverdue(now);
    final status = done
        ? 'selesai'
        : overdue
        ? 'terlewat'
        : (o.snoozedUntil != null ? 'ditunda' : 'aktif');
    return Semantics(
      button: true,
      label:
          '${o.allDay ? 'Tanpa jam' : 'Jam ${IdFormat.timeRange(o)}'}, '
          '${o.title}, kategori ${o.category.label}, $status',
      excludeSemantics: true,
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card - 4),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.card - 4),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: style.dot,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 52),
                  child: Text(
                    o.allDay ? 'Tanpa jam' : IdFormat.time(o.start),
                    style: text.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: done ? AppColors.textMuted : AppColors.text,
                    ),
                  ),
                ),
                Container(
                  width: 1,
                  height: 32,
                  margin: const EdgeInsets.symmetric(horizontal: 12),
                  color: AppColors.outline,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        o.title,
                        style: text.titleSmall?.copyWith(
                          color: done ? AppColors.textMuted : AppColors.text,
                          decoration: done ? TextDecoration.lineThrough : null,
                        ),
                      ),
                      if (showCategory || done || overdue) ...[
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            if (showCategory) CategoryChip(o.category),
                            if (done || overdue || o.snoozedUntil != null)
                              StatusChip(occurrence: o, now: now),
                          ],
                        ),
                      ],
                    ],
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
