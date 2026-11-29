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

  static const int maxTodayRows = 4;
  static const int maxTomorrowRows = 3;

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    return SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: services.settings,
        builder: (context, _) {
          final now = services.clock.now();
          final today = dateOnly(now);
          return SimulatedState(
            screen: SimScreen.beranda,
            builder: (context, forceEmpty) => RepoQuery<List<Occurrence>>(
              queryKey: today,
              query: (repo) => repo.occurrencesBetween(
                DateTime(today.year, today.month, today.day - 30),
                DateTime(today.year, today.month, today.day + 400),
              ),
              builder: (context, all) => _HomeContent(
                items: forceEmpty ? const [] : all,
                now: now,
                name: services.settings.displayName,
                isSample: services.repository.isSampleData,
                onSeeAll: onSeeAll,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _HomeContent extends StatefulWidget {
  const _HomeContent({
    required this.items,
    required this.now,
    required this.name,
    required this.isSample,
    required this.onSeeAll,
  });

  final List<Occurrence> items;
  final DateTime now;
  final String name;
  final bool isSample;
  final ValueChanged<DateTime> onSeeAll;

  @override
  State<_HomeContent> createState() => _HomeContentState();
}

/// Beranda tanpa strip 7 hari (keputusan pengguna 30 Nov 2026): kegiatan
/// berikutnya, Hari ini, lalu Besok yang bisa dilipat.
class _HomeContentState extends State<_HomeContent> {
  bool _tomorrowOpen = true;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final now = widget.now;
    final items = widget.items;
    final today = dateOnly(now);
    final tomorrow = DateTime(today.year, today.month, today.day + 1);
    final next = nextUpcoming(items, now);
    final todayItems = items.where((o) => isSameDay(o.start, today)).toList();
    final summary = summarize(todayItems);
    final overdue =
        items
            .where(
              (o) =>
                  o.isOverdue(now) &&
                  !o.start.isBefore(today.subtract(const Duration(days: 7))),
            )
            .toList()
          ..sort((a, b) => b.start.compareTo(a.start));
    final listed = todayItems
        .where((o) => o.id != next?.id && !o.isOverdue(now))
        .toList();
    final shown = listed.take(HomeScreen.maxTodayRows).toList();
    final tomorrowAll = items
        .where(
          (o) =>
              isSameDay(o.start, tomorrow) &&
              o.status != OccurrenceStatus.dibatalkan,
        )
        .toList();
    // Kegiatan berikutnya sudah tampil di kartu atas; tetap dihitung.
    final tomorrowItems = tomorrowAll.where((o) => o.id != next?.id).toList();
    final tomorrowShown = tomorrowItems
        .take(HomeScreen.maxTomorrowRows)
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.lg,
        AppSpacing.screen,
        AppSpacing.bottomClearance,
      ),
      children: [
        Semantics(
          header: true,
          child: Text('Halo, ${widget.name}', style: text.headlineMedium),
        ),
        Text(
          IdFormat.fullDate(now),
          style: text.bodyMedium?.copyWith(color: AppColors.textMuted),
        ),
        if (widget.isSample) ...[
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
            onAction: () => AppRoutes.openCreate(context, initialDate: today),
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
        SectionTitle(
          'Hari ini',
          // Flexible: teks 200% tidak meluap ke kanan.
          trailing: Flexible(
            child: Semantics(
              label:
                  'Hari ini: ${summary.total} kegiatan, ${summary.done} selesai',
              excludeSemantics: true,
              child: Text(
                '${summary.total} terjadwal · ${summary.done} selesai',
                textAlign: TextAlign.end,
                style: text.bodySmall?.copyWith(color: AppColors.textMuted),
              ),
            ),
          ),
        ),
        if (listed.isEmpty)
          Text(
            todayItems.isEmpty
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
              onPressed: () => widget.onSeeAll(today),
              child: Text(
                'Lihat semua (${math.max(listed.length, todayItems.length)})',
              ),
            ),
          ),
        const SizedBox(height: AppSpacing.sm),
        InkWell(
          key: const Key('home-tomorrow-toggle'),
          borderRadius: BorderRadius.circular(AppRadius.field),
          onTap: () => setState(() => _tomorrowOpen = !_tomorrowOpen),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      'Besok (${tomorrowAll.length})',
                      style: text.titleMedium,
                    ),
                  ),
                ),
                Icon(
                  _tomorrowOpen ? Icons.expand_less : Icons.expand_more,
                  semanticLabel: _tomorrowOpen
                      ? 'Sembunyikan besok'
                      : 'Tampilkan besok',
                ),
              ],
            ),
          ),
        ),
        if (_tomorrowOpen) ...[
          if (tomorrowItems.isEmpty)
            Text(
              tomorrowAll.isEmpty
                  ? 'Belum ada kegiatan besok.'
                  : 'Tidak ada kegiatan lain besok.',
              style: text.bodyMedium?.copyWith(color: AppColors.textMuted),
            ),
          for (final o in tomorrowShown) ...[
            AgendaRow(
              occurrence: o,
              now: now,
              showCategory: true,
              onTap: () => AppRoutes.openDetail(context, o.id),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          if (tomorrowItems.length > tomorrowShown.length)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const Key('home-see-tomorrow'),
                onPressed: () => widget.onSeeAll(tomorrow),
                child: Text('Lihat semua besok (${tomorrowAll.length})'),
              ),
            ),
        ],
        // Saat kosong, tombol tambah sudah ada di kartu atas.
        if (next != null) ...[
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              key: const Key('home-add'),
              onPressed: () =>
                  AppRoutes.openCreate(context, initialDate: today),
              icon: const Icon(Icons.add),
              label: const Text('Tambah pengingat'),
            ),
          ),
        ],
      ],
    );
  }
}
