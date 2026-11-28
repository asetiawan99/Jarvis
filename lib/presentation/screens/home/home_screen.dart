import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../app/routes.dart';
import '../../../app/simulation.dart';
import '../../../domain/clock.dart';
import '../../../domain/models.dart';
import '../../actions.dart';
import '../../components/chips.dart';
import '../../components/event_cards.dart';
import '../../components/layout.dart';
import '../../components/repo_query.dart';
import '../../components/state_views.dart';
import '../../components/week_strip.dart';
import '../../format/id_format.dart';
import '../../theme/tokens.dart';
import '../../components/reminder_banners.dart';

/// UI-01 Beranda.
class HomeScreen extends StatelessWidget {
  const HomeScreen({
    required this.selectedDate,
    required this.onSeeAll,
    super.key,
  });

  final ValueNotifier<DateTime> selectedDate;
  final ValueChanged<DateTime> onSeeAll;

  static const int maxTodayRows = 3;

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    return SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: Listenable.merge([selectedDate, services.settings]),
        builder: (context, _) {
          final now = services.clock.now();
          final today = dateOnly(now);
          final selected = selectedDate.value;
          return SimulatedState(
            screen: SimScreen.beranda,
            builder: (context, forceEmpty) => RepoQuery<List<Occurrence>>(
              queryKey: selected,
              query: (repo) => repo.occurrencesBetween(
                _min(
                  DateTime(today.year, today.month, today.day - 30),
                  selected,
                ),
                _max(
                  DateTime(today.year, today.month, today.day + 400),
                  DateTime(selected.year, selected.month, selected.day + 1),
                ),
              ),
              builder: (context, all) => _HomeContent(
                items: forceEmpty ? const [] : all,
                now: now,
                selected: selected,
                name: services.settings.displayName,
                isSample: services.repository.isSampleData,
                onSelectDay: (d) => selectedDate.value = d,
                onSeeAll: onSeeAll,
              ),
            ),
          );
        },
      ),
    );
  }

  static DateTime _min(DateTime a, DateTime b) => a.isBefore(b) ? a : b;
  static DateTime _max(DateTime a, DateTime b) => a.isAfter(b) ? a : b;
}

class _HomeContent extends StatelessWidget {
  const _HomeContent({
    required this.items,
    required this.now,
    required this.selected,
    required this.name,
    required this.isSample,
    required this.onSelectDay,
    required this.onSeeAll,
  });

  final List<Occurrence> items;
  final DateTime now;
  final DateTime selected;
  final String name;
  final bool isSample;
  final ValueChanged<DateTime> onSelectDay;
  final ValueChanged<DateTime> onSeeAll;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final today = dateOnly(now);
    final next = nextUpcoming(items, now);
    final dayItems = items.where((o) => isSameDay(o.start, selected)).toList();
    final summary = summarize(dayItems);
    final overdue =
        items
            .where(
              (o) =>
                  o.isOverdue(now) &&
                  !o.start.isBefore(today.subtract(const Duration(days: 7))),
            )
            .toList()
          ..sort((a, b) => b.start.compareTo(a.start));
    final listed = dayItems
        .where((o) => o.id != next?.id && !o.isOverdue(now))
        .toList();
    final shown = listed.take(HomeScreen.maxTodayRows).toList();
    final isToday = isSameDay(selected, today);
    final dayLabel = isToday
        ? 'Agenda hari ini'
        : 'Agenda ${IdFormat.dayMonth(selected)}';

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.lg,
        AppSpacing.screen,
        AppSpacing.bottomClearance,
      ),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text('Halo, $name', style: text.headlineMedium),
                  ),
                  Text(
                    IdFormat.fullDate(now),
                    style: text.bodyMedium?.copyWith(
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const OfflineChip(),
          ],
        ),
        if (isSample) ...[
          const SizedBox(height: AppSpacing.sm),
          const Align(
            alignment: Alignment.centerLeft,
            child: SampleDataBadge(
              label: 'Data contoh · perubahan hilang saat aplikasi ditutup',
            ),
          ),
        ],
        const ReminderBanners(),
        const SizedBox(height: AppSpacing.lg),
        WeekStrip(selected: selected, today: today, onSelected: onSelectDay),
        const SizedBox(height: AppSpacing.lg),
        if (next != null)
          NextEventCard(
            occurrence: next,
            now: now,
            onDone: () => AgendaActions.markDone(context, next),
            onSnooze: () => AgendaActions.snooze(context, next),
            onOpen: () => AppRoutes.openDetail(context, next.id),
          )
        else
          EmptyView(
            title: 'Tidak ada kegiatan berikutnya',
            message: 'Tambahkan pengingat lewat formulir atau Asisten.',
            actionLabel: 'Tambah pengingat',
            onAction: () =>
                AppRoutes.openCreate(context, initialDate: selected),
          ),
        const SizedBox(height: AppSpacing.md),
        Semantics(
          label:
              '${isToday ? 'Hari ini' : IdFormat.dayMonth(selected)}: '
              '${summary.total} kegiatan, ${summary.done} selesai',
          excludeSemantics: true,
          child: Row(
            children: [
              const Icon(Icons.check, size: 18, color: AppColors.textMuted),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${summary.total} terjadwal · ${summary.done} selesai'
                  '${isToday ? '' : ' (${IdFormat.shortDate(selected)})'}',
                  style: text.bodyMedium?.copyWith(color: AppColors.textMuted),
                ),
              ),
            ],
          ),
        ),
        if (overdue.isNotEmpty) ...[
          SectionTitle('Terlewat (${overdue.length})'),
          for (final o in overdue.take(3)) ...[
            AgendaRow(
              occurrence: o,
              now: now,
              onTap: () => AppRoutes.openDetail(context, o.id),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ],
        SectionTitle(dayLabel),
        if (listed.isEmpty)
          Text(
            dayItems.isEmpty
                ? 'Tidak ada kegiatan pada hari ini.'
                : 'Tidak ada kegiatan lain.',
            style: text.bodyMedium?.copyWith(color: AppColors.textMuted),
          ),
        for (final o in shown) ...[
          AgendaRow(
            occurrence: o,
            now: now,
            showCategory: true,
            onTap: () => AppRoutes.openDetail(context, o.id),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (listed.length > shown.length)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              key: const Key('home-see-all'),
              onPressed: () => onSeeAll(selected),
              child: Text(
                'Lihat semua (${math.max(listed.length, dayItems.length)})',
              ),
            ),
          ),
        const SizedBox(height: AppSpacing.md),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            key: const Key('home-add'),
            onPressed: () =>
                AppRoutes.openCreate(context, initialDate: selected),
            icon: const Icon(Icons.add),
            label: const Text('Pengingat'),
          ),
        ),
      ],
    );
  }
}
