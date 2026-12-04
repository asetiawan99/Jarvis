import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../app/routes.dart';
import '../../../app/simulation.dart';
import '../../../domain/clock.dart';
import '../../../domain/models.dart';
import '../../components/chips.dart';
import '../../components/event_cards.dart';
import '../../components/month_calendar.dart';
import '../../components/repo_query.dart';
import '../../components/state_views.dart';
import '../../format/id_format.dart';
import '../../theme/tokens.dart';

/// UI-03 Agenda: kalender bulan, filter kategori, daftar tanggal terpilih.
class AgendaScreen extends StatefulWidget {
  const AgendaScreen({required this.selectedDate, super.key});

  final ValueNotifier<DateTime> selectedDate;

  @override
  State<AgendaScreen> createState() => _AgendaScreenState();
}

class _AgendaScreenState extends State<AgendaScreen> {
  late DateTime _month;
  Category? _filter; // null = Semua

  @override
  void initState() {
    super.initState();
    _month = _monthOf(widget.selectedDate.value);
    widget.selectedDate.addListener(_syncMonth);
  }

  @override
  void dispose() {
    widget.selectedDate.removeListener(_syncMonth);
    super.dispose();
  }

  void _syncMonth() {
    final m = _monthOf(widget.selectedDate.value);
    if (m != _month) setState(() => _month = m);
  }

  static DateTime _monthOf(DateTime d) => DateTime(d.year, d.month);

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final text = Theme.of(context).textTheme;
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.lg,
              AppSpacing.screen,
              AppSpacing.sm,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text('Agenda', style: text.headlineMedium),
                  ),
                ),
                OutlinedButton.icon(
                  key: const Key('agenda-import'),
                  onPressed: () => AppRoutes.openImport(context),
                  icon: const Icon(Icons.upload_outlined),
                  label: const Text('Impor'),
                ),
              ],
            ),
          ),
          Expanded(
            child: SimulatedState(
              screen: SimScreen.agenda,
              builder: (context, forceEmpty) =>
                  ValueListenableBuilder<DateTime>(
                    valueListenable: widget.selectedDate,
                    builder: (context, selected, _) {
                      final from = DateTime(_month.year, _month.month);
                      final to = DateTime(_month.year, _month.month + 1);
                      final qFrom = selected.isBefore(from)
                          ? dateOnly(selected)
                          : from;
                      final qTo = !selected.isBefore(to)
                          ? DateTime(
                              selected.year,
                              selected.month,
                              selected.day + 1,
                            )
                          : to;
                      return RepoQuery<List<Occurrence>>(
                        queryKey: (_month, selected),
                        query: (repo) => repo.occurrencesBetween(qFrom, qTo),
                        builder: (context, all) => _content(
                          context,
                          forceEmpty ? const [] : all,
                          selected,
                          services.clock.now(),
                        ),
                      );
                    },
                  ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _content(
    BuildContext context,
    List<Occurrence> all,
    DateTime selected,
    DateTime now,
  ) {
    final text = Theme.of(context).textTheme;
    // Satu titik per kegiatan (kecuali yang dibatalkan), urut jam.
    final sorted = [...all]..sort((a, b) => a.start.compareTo(b.start));
    final markers = <DateTime, List<Category>>{};
    for (final o in sorted) {
      if (_filter != null && o.category != _filter) continue;
      if (o.status == OccurrenceStatus.dibatalkan) continue;
      markers.putIfAbsent(dateOnly(o.start), () => []).add(o.category);
    }
    final dayItems = all
        .where((o) => isSameDay(o.start, selected))
        .where((o) => _filter == null || o.category == _filter)
        .toList();
    final filters = <Category?>[null, ...Category.values];

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.sm,
        AppSpacing.screen,
        AppSpacing.bottomClearance,
      ),
      children: [
        MonthCalendar(
          month: _month,
          selected: selected,
          today: dateOnly(now),
          markers: markers,
          onSelected: (d) => widget.selectedDate.value = d,
          onMonthChanged: (m) => setState(() => _month = m),
        ),
        const SizedBox(height: AppSpacing.lg),
        FilterPills<Category?>(
          values: filters,
          selected: _filter,
          labelOf: (c) => c?.label ?? 'Semua',
          iconOf: (c) => c == null ? null : CategoryStyle.of(c).icon,
          styleOf: (c) => c == null ? null : CategoryStyle.of(c),
          onSelected: (c) => setState(() => _filter = c),
        ),
        const SizedBox(height: AppSpacing.lg),
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  IdFormat.dayMonth(selected),
                  style: text.titleMedium,
                ),
              ),
            ),
            TextButton.icon(
              key: const Key('agenda-add'),
              onPressed: () =>
                  AppRoutes.openCreate(context, initialDate: selected),
              icon: const Icon(Icons.add),
              label: const Text('Tambah'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        if (dayItems.isEmpty)
          EmptyView(
            title: _filter == null
                ? 'Tidak ada kegiatan'
                : 'Tidak ada kegiatan ${_filter!.label}',
            message: 'Pada ${IdFormat.fullDate(selected)}.',
            actionLabel: 'Tambah kegiatan',
            onAction: () =>
                AppRoutes.openCreate(context, initialDate: selected),
          ),
        for (final o in dayItems) ...[
          AgendaRow(
            occurrence: o,
            now: now,
            onTap: () => AppRoutes.openDetail(context, o.id),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
      ],
    );
  }
}
