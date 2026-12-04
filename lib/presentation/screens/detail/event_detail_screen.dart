import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../app/routes.dart';
import '../../../app/simulation.dart';
import '../../../domain/models.dart';
import '../../actions.dart';
import '../../components/chips.dart';
import '../../components/layout.dart';
import '../../components/repo_query.dart';
import '../../components/state_views.dart';
import '../../format/id_format.dart';
import '../../theme/tokens.dart';

/// UI-04 Detail pengingat.
class EventDetailScreen extends StatelessWidget {
  const EventDetailScreen({required this.occurrenceId, super.key});

  final String occurrenceId;

  @override
  Widget build(BuildContext context) {
    return SimulatedState(
      screen: SimScreen.detail,
      builder: (context, forceEmpty) => RepoQuery<Occurrence?>(
        queryKey: occurrenceId,
        query: (repo) => repo.occurrence(occurrenceId),
        builder: (context, o) {
          if (o == null || forceEmpty) {
            return const Scaffold(
              appBar: ScreenHeader(title: 'Detail pengingat'),
              body: Padding(
                padding: EdgeInsets.all(AppSpacing.screen),
                child: EmptyView(
                  icon: Icons.event_busy_outlined,
                  title: 'Kegiatan tidak ditemukan',
                  message: 'Mungkin sudah dihapus atau dibatalkan.',
                ),
              ),
            );
          }
          return _DetailBody(occurrence: o);
        },
      ),
    );
  }
}

class _DetailBody extends StatelessWidget {
  const _DetailBody({required this.occurrence});

  final Occurrence occurrence;

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final now = services.clock.now();
    final text = Theme.of(context).textTheme;
    final o = occurrence;
    final reminderAt = o.reminderAt;
    return Scaffold(
      appBar: ScreenHeader(
        title: 'Detail pengingat',
        actions: [
          PopupMenuButton<String>(
            key: const Key('detail-menu'),
            tooltip: 'Menu lainnya',
            onSelected: (v) async {
              if (v == 'edit') {
                await AppRoutes.openEdit(context, o);
              } else if (v == 'delete') {
                final deleted = await AgendaActions.delete(context, o);
                if (deleted && context.mounted) Navigator.of(context).pop();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Ubah')),
              PopupMenuItem(
                key: Key('detail-delete'),
                value: 'delete',
                child: Text('Hapus'),
              ),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          0,
          AppSpacing.screen,
          AppSpacing.xxxl,
        ),
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.xl),
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(AppRadius.cardLarge),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: const BoxDecoration(
                    color: AppColors.surface,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.notifications_none_rounded,
                    color: AppColors.primaryDeep,
                  ),
                ),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        o.allDay ? 'Tanpa jam' : IdFormat.timeRange(o),
                        style: o.allDay || o.end != null
                            ? text.headlineMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              )
                            : text.displaySmall,
                      ),
                      const SizedBox(height: 4),
                      Text(o.title, style: text.titleLarge),
                      Text(
                        '${IdFormat.fullDate(o.start)}'
                        '${o.details.zoneLabel.isEmpty || o.allDay ? '' : ' · ${o.details.zoneLabel}'}',
                        style: text.bodyMedium?.copyWith(
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      StatusChip(occurrence: o, now: now),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          SectionCard(
            children: [
              DetailRow(
                icon: Icons.work_outline,
                label: 'Kategori',
                valueWidget: CategoryChip(o.category),
                onTap: () => AppRoutes.openEdit(context, o),
              ),
              DetailRow(
                icon: Icons.repeat,
                label: 'Ulangi',
                value: o.details.repeat.describe(o.start),
                onTap: () => AppRoutes.openEdit(context, o),
              ),
              DetailRow(
                icon: o.details.alert == AlertType.alarm
                    ? Icons.alarm
                    : Icons.notifications_none,
                label: 'Pengingat',
                value: [
                  reminderAt == null
                      ? o.details.reminder.label
                      : o.snoozedUntil != null
                      ? 'Ditunda ke ${IdFormat.time(reminderAt)}'
                      : o.details.reminder.label,
                  if (o.details.reminder != ReminderOption.none)
                    o.details.alert.label,
                ].join(' · '),
                onTap: () => AppRoutes.openEdit(context, o),
              ),
              if (o.details.note.isNotEmpty)
                DetailRow(
                  icon: Icons.notes,
                  label: 'Catatan',
                  value: o.details.note,
                ),
              if (o.batchId != null)
                DetailRow(
                  icon: Icons.inventory_2_outlined,
                  label: 'Kelompok impor',
                  value: 'Lihat',
                  onTap: () => AppRoutes.openImportBatch(context, o.batchId!),
                ),
            ],
          ),
          if (o.isActive) ...[
            const SectionTitle('Tunda pengingat'),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                _snoozeChip(context, o, '10', '10 menit'),
                _snoozeChip(context, o, '30', '30 menit'),
                _snoozeChip(context, o, 'pick', 'Pilih waktu'),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            FilledButton.icon(
              key: const Key('detail-done'),
              onPressed: () => AgendaActions.markDone(context, o),
              icon: const Icon(Icons.check),
              label: const Text('Tandai selesai'),
            ),
          ] else if (o.isDone) ...[
            const SizedBox(height: AppSpacing.xl),
            NoticeBanner(
              icon: Icons.check_circle_outline,
              background: AppColors.successSoft,
              foreground: AppColors.success,
              message: o.completedAt == null
                  ? 'Sudah selesai.'
                  : 'Selesai ${IdFormat.fullDate(o.completedAt!)} '
                        'pukul ${IdFormat.time(o.completedAt!)}.',
            ),
            const SizedBox(height: AppSpacing.md),
            OutlinedButton.icon(
              key: const Key('detail-undo'),
              onPressed: () => AgendaActions.undoDone(context, o),
              icon: const Icon(Icons.undo),
              label: const Text('Urungkan selesai'),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            key: const Key('detail-edit'),
            onPressed: () => AppRoutes.openEdit(context, o),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Ubah pengingat'),
          ),
          const SizedBox(height: AppSpacing.xl),
          if (services.settings.hideOnLockScreen)
            const NoticeBanner(
              icon: Icons.lock_outline,
              message:
                  'Isi disembunyikan di layar kunci. Judul kegiatan tampil '
                  'setelah HP dibuka.',
            ),
          if (services.repository.isSampleData) ...[
            const SizedBox(height: AppSpacing.sm),
            const NoticeBanner(
              icon: Icons.science_outlined,
              background: AppColors.warningSoft,
              foreground: AppColors.warning,
              message: 'Data contoh di memori: tidak ada alarm yang dipasang.',
            ),
          ] else if (services.reminders?.status.blocked ?? false) ...[
            const SizedBox(height: AppSpacing.sm),
            NoticeBanner(
              icon: Icons.notifications_off_outlined,
              background: AppColors.warningSoft,
              foreground: AppColors.warning,
              message:
                  'Pengingat terhambat: notifikasi belum diizinkan. Kegiatan '
                  'tetap tersimpan.',
              onTap: () => AppRoutes.openReadiness(context),
            ),
          ],
        ],
      ),
    );
  }

  Widget _snoozeChip(
    BuildContext context,
    Occurrence o,
    String code,
    String label,
  ) {
    return ActionChip(
      key: Key('detail-snooze-$code'),
      label: Text(label),
      onPressed: () => AgendaActions.snoozeWith(context, o, code),
    );
  }
}
