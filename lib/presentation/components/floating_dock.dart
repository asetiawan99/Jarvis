import 'package:flutter/material.dart';

import '../theme/tokens.dart';

class DockItem {
  const DockItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
}

/// Dock navigasi terpisah di bawah (PRD §6). Tab aktif: pill hijau muda + label.
class FloatingDock extends StatelessWidget {
  const FloatingDock({
    required this.items,
    required this.currentIndex,
    required this.onSelected,
    super.key,
  });

  static const double height = 72;

  final List<DockItem> items;
  final int currentIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      constraints: const BoxConstraints(minHeight: height),
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.cardLarge + 4),
        boxShadow: AppShadows.floating,
      ),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++)
            Expanded(
              child: Semantics(
                selected: i == currentIndex,
                button: true,
                label: items[i].label,
                excludeSemantics: true,
                child: InkWell(
                  key: Key('dock-${items[i].label}'),
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  onTap: () => onSelected(i),
                  child: AnimatedContainer(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 180),
                    constraints: const BoxConstraints(minHeight: 56),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: AppSpacing.xs,
                    ),
                    decoration: BoxDecoration(
                      color: i == currentIndex
                          ? AppColors.primarySoft
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(AppRadius.card),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          i == currentIndex
                              ? items[i].activeIcon
                              : items[i].icon,
                          color: i == currentIndex
                              ? AppColors.primaryDeep
                              : AppColors.text,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          items[i].label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.labelSmall?.copyWith(
                            color: i == currentIndex
                                ? AppColors.primaryDeep
                                : AppColors.text,
                            fontWeight: i == currentIndex
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
