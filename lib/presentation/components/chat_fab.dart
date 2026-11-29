import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../data/settings_store.dart';
import '../theme/tokens.dart';

/// Tombol chat melayang yang bisa dipindah (PRD §6, task A8).
///
/// - Ketuk: buka Asisten.
/// - Tahan lalu geser: pindahkan; saat dilepas menempel ke tepi kiri/kanan.
/// - Posisi disimpan sebagai sisi + pecahan vertikal agar tetap valid
///   setelah ukuran layar berubah.
/// - Pembaca layar: tindakan "Pindah ke kiri/kanan" dan "Reset posisi".
///
/// Harus ditempatkan langsung di dalam [Stack] yang menutupi area konten.
class DraggableChatButton extends StatefulWidget {
  const DraggableChatButton({
    required this.settings,
    required this.onOpen,
    required this.bottomInset,
    super.key,
  });

  final SettingsStore settings;
  final VoidCallback onOpen;

  /// Ruang bawah yang tidak boleh ditutupi (dock + margin).
  final double bottomInset;

  static const double size = 60;
  static const double edgeMargin = 16;
  static const double topMargin = 16;

  @override
  State<DraggableChatButton> createState() => _DraggableChatButtonState();
}

class _DraggableChatButtonState extends State<DraggableChatButton> {
  Offset? _dragPosition; // posisi kiri-atas saat sedang digeser
  bool _dragging = false;

  SettingsStore get _settings => widget.settings;

  @override
  void initState() {
    super.initState();
    _settings.addListener(_onSettings);
  }

  @override
  void didUpdateWidget(DraggableChatButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.settings, widget.settings)) {
      oldWidget.settings.removeListener(_onSettings);
      widget.settings.addListener(_onSettings);
    }
  }

  @override
  void dispose() {
    _settings.removeListener(_onSettings);
    super.dispose();
  }

  void _onSettings() {
    if (mounted) setState(() {});
  }

  ({double minY, double maxY}) _verticalRange(
    BoxConstraints c,
    EdgeInsets pad,
  ) {
    final minY = pad.top + DraggableChatButton.topMargin;
    final maxY =
        (c.maxHeight -
                widget.bottomInset -
                DraggableChatButton.size -
                AppSpacing.md)
            .clamp(minY, double.infinity);
    return (minY: minY, maxY: maxY);
  }

  double _xFor(DockSide side, BoxConstraints c, EdgeInsets pad) =>
      side == DockSide.left
      ? pad.left + DraggableChatButton.edgeMargin
      : c.maxWidth -
            pad.right -
            DraggableChatButton.edgeMargin -
            DraggableChatButton.size;

  Future<void> _snap(BoxConstraints c, EdgeInsets pad) async {
    final pos = _dragPosition;
    if (pos == null) return;
    final center = pos.dx + DraggableChatButton.size / 2;
    final side = center < c.maxWidth / 2 ? DockSide.left : DockSide.right;
    final range = _verticalRange(c, pad);
    final span = range.maxY - range.minY;
    final fraction = span <= 0
        ? 1.0
        : ((pos.dy - range.minY) / span).clamp(0.0, 1.0);
    setState(() {
      _dragging = false;
      _dragPosition = null;
    });
    await _settings.setChatPosition(side, fraction);
    if (!_settings.chatHintSeen) await _settings.markChatHintSeen();
  }

  void _announce(String message) {
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final pad = MediaQuery.paddingOf(context);
        final range = _verticalRange(c, pad);
        final side = _settings.chatSide;
        final restY =
            range.minY + (range.maxY - range.minY) * _settings.chatFraction;
        final restX = _xFor(side, c, pad);
        final pos = _dragPosition ?? Offset(restX, restY);
        final reduceMotion = MediaQuery.disableAnimationsOf(context);
        final showHint = !_settings.chatHintSeen && !_dragging;

        final button = KeyedSubtree(
          key: const ValueKey('fab-button'),
          child: Semantics(
            button: true,
            label: 'Buka Asisten',
            hint: 'Tahan lalu geser untuk memindahkan',
            customSemanticsActions: {
              const CustomSemanticsAction(label: 'Pindah ke kiri'): () {
                unawaited(
                  _settings.setChatPosition(
                    DockSide.left,
                    _settings.chatFraction,
                  ),
                );
                _announce('Tombol Asisten dipindah ke kiri');
              },
              const CustomSemanticsAction(label: 'Pindah ke kanan'): () {
                unawaited(
                  _settings.setChatPosition(
                    DockSide.right,
                    _settings.chatFraction,
                  ),
                );
                _announce('Tombol Asisten dipindah ke kanan');
              },
              const CustomSemanticsAction(label: 'Reset posisi'): () {
                unawaited(_settings.resetChatPosition());
                _announce('Posisi tombol Asisten direset');
              },
            },
            child: GestureDetector(
              key: const Key('chat-fab'),
              behavior: HitTestBehavior.opaque,
              onTap: widget.onOpen,
              onLongPressStart: (_) => setState(() {
                _dragging = true;
                _dragPosition = pos;
              }),
              onLongPressMoveUpdate: (d) => setState(() {
                final x = (restX + d.offsetFromOrigin.dx).clamp(
                  pad.left,
                  c.maxWidth - pad.right - DraggableChatButton.size,
                );
                final y = (restY + d.offsetFromOrigin.dy).clamp(
                  range.minY,
                  range.maxY,
                );
                _dragPosition = Offset(x, y);
              }),
              onLongPressEnd: (_) => unawaited(_snap(c, pad)),
              onLongPressCancel: () => setState(() {
                _dragging = false;
                _dragPosition = null;
              }),
              child: AnimatedScale(
                scale: _dragging ? 1.08 : 1,
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 120),
                child: Container(
                  width: DraggableChatButton.size,
                  height: DraggableChatButton.size,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: AppShadows.floating,
                  ),
                  child: const Icon(
                    Icons.chat_bubble_outline_rounded,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
              ),
            ),
          ),
        );

        final label = ExcludeSemantics(
          key: const ValueKey('fab-label'),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
            child: Text(
              'Asisten',
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(color: AppColors.primaryDeep),
            ),
          ),
        );

        final onLeft = (_dragPosition?.dx ?? restX) < c.maxWidth / 2;
        final row = Row(
          mainAxisSize: MainAxisSize.min,
          children: onLeft
              ? [button, const SizedBox(width: 8), label]
              : [label, const SizedBox(width: 8), button],
        );

        return Stack(
          clipBehavior: Clip.none,
          children: [
            AnimatedPositioned(
              duration: _dragging || reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              top: pos.dy,
              left: onLeft ? pos.dx : null,
              right: onLeft
                  ? null
                  : c.maxWidth - pos.dx - DraggableChatButton.size,
              child: row,
            ),
            if (showHint)
              Positioned(
                left: AppSpacing.screen,
                right: AppSpacing.screen,
                top: (pos.dy - 64).clamp(pad.top, double.infinity),
                child: _HintBubble(
                  onDismiss: () => unawaited(_settings.markChatHintSeen()),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _HintBubble extends StatelessWidget {
  const _HintBubble({required this.onDismiss});

  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: Material(
        color: AppColors.text,
        borderRadius: BorderRadius.circular(AppRadius.field),
        child: Padding(
          padding: const EdgeInsets.only(left: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  'Tahan lalu geser untuk memindahkan tombol Asisten.',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: Colors.white),
                ),
              ),
              IconButton(
                key: const Key('chat-hint-dismiss'),
                tooltip: 'Tutup petunjuk',
                onPressed: onDismiss,
                icon: const Icon(Icons.close, color: Colors.white, size: 18),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
