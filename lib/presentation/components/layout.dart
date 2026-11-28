import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// Kepala layar sekunder: tombol kembali, judul, aksi.
class ScreenHeader extends StatelessWidget implements PreferredSizeWidget {
  const ScreenHeader({
    required this.title,
    this.subtitle,
    this.trailing,
    this.actions = const [],
    super.key,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final List<Widget> actions;

  @override
  Size get preferredSize => const Size.fromHeight(72);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AppBar(
      toolbarHeight: 72,
      titleSpacing: 0,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  title,
                  style: text.titleLarge,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
            ],
          ),
          if (subtitle != null)
            Text(
              subtitle!,
              style: text.bodySmall?.copyWith(color: AppColors.textMuted),
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
      actions: actions,
    );
  }
}

/// Kartu putih untuk mengelompokkan baris.
class SectionCard extends StatelessWidget {
  const SectionCard({required this.children, this.padding, super.key});

  final List<Widget> children;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.card),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: padding ?? const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {this.trailing, super.key});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xl, bottom: AppSpacing.sm),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Baris detail: ikon, label, nilai, panah opsional (UI-04, UI-06).
class DetailRow extends StatelessWidget {
  const DetailRow({
    required this.icon,
    required this.label,
    this.value,
    this.valueWidget,
    this.onTap,
    this.enabled = true,
    super.key,
  });

  final IconData icon;
  final String label;
  final String? value;
  final Widget? valueWidget;
  final VoidCallback? onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final color = enabled ? AppColors.text : AppColors.textMuted;
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Icon(icon, color: color),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                flex: 3,
                child: Text(
                  label,
                  style: text.bodyLarge?.copyWith(color: color),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                flex: 4,
                child: Align(
                  alignment: Alignment.centerRight,
                  child:
                      valueWidget ??
                      Text(
                        value ?? '',
                        textAlign: TextAlign.right,
                        style: text.bodyMedium?.copyWith(
                          color: AppColors.textMuted,
                        ),
                      ),
                ),
              ),
              if (onTap != null && enabled) ...[
                const SizedBox(width: 4),
                const Icon(Icons.chevron_right, color: AppColors.textMuted),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Pita informasi (simulasi, privasi, keterbatasan).
class NoticeBanner extends StatelessWidget {
  const NoticeBanner({
    required this.message,
    this.icon = Icons.info_outline,
    this.background = AppColors.surfaceMuted,
    this.foreground = AppColors.textMuted,
    this.onTap,
    super.key,
  });

  final String message;
  final IconData icon;
  final Color background;
  final Color foreground;

  /// Bila diisi, banner menjadi tombol (mis. ke layar perbaikan).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.field);
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: foreground),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: foreground),
            ),
          ),
          if (onTap != null) Icon(Icons.chevron_right, color: foreground),
        ],
      ),
    );
    return Material(
      color: background,
      borderRadius: radius,
      child: onTap == null
          ? SizedBox(width: double.infinity, child: content)
          : InkWell(
              borderRadius: radius,
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: 48,
                  minWidth: double.infinity,
                ),
                child: content,
              ),
            ),
    );
  }
}

/// Stepper impor: Pilih → Periksa → Hasil (UI-07–09).
class ImportStepper extends StatelessWidget {
  const ImportStepper({required this.current, super.key});

  static const steps = ['Pilih file', 'Periksa', 'Hasil'];

  /// Indeks langkah aktif (0..2).
  final int current;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      label: 'Langkah ${current + 1} dari ${steps.length}: ${steps[current]}',
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < steps.length; i++) ...[
            if (i > 0)
              Expanded(
                child: Container(
                  height: 2,
                  margin: const EdgeInsets.only(top: 13),
                  color: i <= current ? AppColors.primary : AppColors.outline,
                ),
              ),
            Expanded(
              flex: 2,
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: i <= current
                        ? AppColors.primary
                        : AppColors.outline,
                    child: i < current
                        ? const Icon(Icons.check, size: 16, color: Colors.white)
                        : Text(
                            '${i + 1}',
                            style: text.labelMedium?.copyWith(
                              color: i <= current
                                  ? Colors.white
                                  : AppColors.text,
                            ),
                          ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    steps[i],
                    textAlign: TextAlign.center,
                    style: text.labelSmall?.copyWith(
                      color: i == current
                          ? AppColors.primaryDeep
                          : AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
