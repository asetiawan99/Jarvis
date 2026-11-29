import 'package:flutter/material.dart';

import '../../domain/models.dart';
import '../theme/tokens.dart';

/// Pill kecil dengan ikon dan label.
class InfoPill extends StatelessWidget {
  const InfoPill({
    required this.label,
    required this.background,
    required this.foreground,
    this.icon,
    super.key,
  });

  final String label;
  final IconData? icon;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: foreground),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: foreground),
            ),
          ),
        ],
      ),
    );
  }
}

/// Kategori selalu tampil dengan ikon dan nama, bukan warna saja.
class CategoryChip extends StatelessWidget {
  const CategoryChip(this.category, {super.key});

  final Category category;

  @override
  Widget build(BuildContext context) {
    final style = CategoryStyle.of(category);
    return Semantics(
      label: 'Kategori ${category.label}',
      excludeSemantics: true,
      child: InfoPill(
        label: category.label,
        icon: style.icon,
        background: style.background,
        foreground: style.foreground,
      ),
    );
  }
}

class StatusChip extends StatelessWidget {
  const StatusChip({required this.occurrence, required this.now, super.key});

  final Occurrence occurrence;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final o = occurrence;
    if (o.isDone) {
      return const InfoPill(
        label: 'Selesai',
        icon: Icons.check_circle_outline,
        background: AppColors.successSoft,
        foreground: AppColors.success,
      );
    }
    if (o.status == OccurrenceStatus.dibatalkan) {
      return const InfoPill(
        label: 'Dibatalkan',
        icon: Icons.block,
        background: AppColors.surfaceMuted,
        foreground: AppColors.textMuted,
      );
    }
    if (o.isOverdue(now)) {
      return const InfoPill(
        label: 'Terlewat',
        icon: Icons.history,
        background: AppColors.dangerSoft,
        foreground: AppColors.danger,
      );
    }
    if (o.snoozedUntil != null) {
      return const InfoPill(
        label: 'Ditunda',
        icon: Icons.snooze,
        background: AppColors.warningSoft,
        foreground: AppColors.warning,
      );
    }
    return const InfoPill(
      label: 'Aktif',
      icon: Icons.radio_button_checked,
      background: AppColors.primarySoft,
      foreground: AppColors.primaryDeep,
    );
  }
}

/// Mode offline selalu benar di aplikasi ini (tidak ada fitur online).
class OfflineChip extends StatelessWidget {
  const OfflineChip({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Offline. Semua data diproses di perangkat.',
      excludeSemantics: true,
      child: const InfoPill(
        label: 'Offline',
        icon: Icons.wifi_off_rounded,
        background: AppColors.primarySoft,
        foreground: AppColors.primaryDeep,
      ),
    );
  }
}

/// Label wajib untuk data simulasi Tahap A (PRD §7).
class SampleDataBadge extends StatelessWidget {
  const SampleDataBadge({this.label = 'Data contoh', super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return InfoPill(
      label: label,
      icon: Icons.science_outlined,
      background: AppColors.warningSoft,
      foreground: AppColors.warning,
    );
  }
}

/// Filter pill tunggal (Semua/Pribadi/Kuliah/Pekerjaan).
class FilterPills<T> extends StatelessWidget {
  const FilterPills({
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
    this.iconOf,
    super.key,
  });

  final List<T> values;
  final T selected;
  final String Function(T) labelOf;
  final IconData? Function(T)? iconOf;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    // Satu baris yang bisa digeser (sesuai mockup), aman untuk teks 200%.
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final v in values) ...[
            if (v != values.first) const SizedBox(width: AppSpacing.sm),
            ChoiceChip(
              label: Text(labelOf(v)),
              avatar: iconOf?.call(v) == null
                  ? null
                  : Icon(iconOf!(v), size: 16, color: AppColors.text),
              selected: v == selected,
              onSelected: (_) => onSelected(v),
              labelStyle: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: v == selected ? AppColors.primaryDeep : AppColors.text,
              ),
              side: v == selected
                  ? BorderSide.none
                  : const BorderSide(color: AppColors.outline),
            ),
          ],
        ],
      ),
    );
  }
}
