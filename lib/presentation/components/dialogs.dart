import 'package:flutter/material.dart';

import '../../domain/models.dart';
import '../theme/tokens.dart';

/// Dialog konfirmasi umum. Mengembalikan true bila dikonfirmasi.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Batal',
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(child: Text(message)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(cancelLabel),
        ),
        FilledButton(
          key: const Key('confirm-ok'),
          style: destructive
              ? FilledButton.styleFrom(backgroundColor: AppColors.danger)
              : null,
          onPressed: () => Navigator.pop(context, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Peringatan keluar dari draf yang sudah diubah (PRD §6, §7).
Future<bool> confirmDiscard(BuildContext context) => confirmAction(
  context,
  title: 'Buang perubahan?',
  message: 'Perubahan yang belum disimpan akan hilang.',
  confirmLabel: 'Buang',
  cancelLabel: 'Lanjut mengedit',
  destructive: true,
);

/// Pilihan cakupan untuk kegiatan berulang (PRD §9).
Future<EditScope?> chooseScope(
  BuildContext context, {
  required String title,
  required String actionLabel,
  String? seriesNote,
}) {
  return showDialog<EditScope>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: Text(
          seriesNote ??
              'Kegiatan ini berulang. Riwayat yang sudah selesai tetap '
                  'dipertahankan.',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        OutlinedButton(
          key: const Key('scope-this'),
          onPressed: () => Navigator.pop(context, EditScope.thisOccurrence),
          child: Text('$actionLabel kemunculan ini'),
        ),
        FilledButton(
          key: const Key('scope-series'),
          onPressed: () => Navigator.pop(context, EditScope.wholeSeries),
          child: Text('$actionLabel seluruh rangkaian'),
        ),
      ],
    ),
  );
}

void showStatus(
  BuildContext context,
  String message, {
  SnackBarAction? action,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), action: action));
}
