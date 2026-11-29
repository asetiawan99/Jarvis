import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../app/import_session.dart';
import '../../../data/import/image_prep.dart';
import '../../../data/sample_import_source.dart';
import '../../../domain/import/file_check.dart';
import '../../../domain/import_models.dart';
import '../../components/dialogs.dart';
import '../../format/id_format.dart';
import 'image_adjust_screen.dart';
import 'import_setup_screen.dart';

/// Memilih file lewat pemilih file Android (tanpa izin penyimpanan),
/// membacanya di latar dengan tombol Batal, lalu membuka layar pengaturan.
Future<void> pickAndOpenImport(
  BuildContext context, {
  ImportBatch? updateTarget,
}) async {
  final PlatformFile? file;
  try {
    file = await FilePicker.pickFile(dialogTitle: 'Pilih file jadwal');
  } on Object {
    if (context.mounted) showStatus(context, 'Pemilih file tidak bisa dibuka.');
    return;
  }
  if (file == null || !context.mounted) return;
  final size = await file.length();
  if (size != null && size > ImportLimits.maxFileMb * 1024 * 1024) {
    if (context.mounted) {
      showStatus(
        context,
        'File lebih dari ${ImportLimits.maxFileMb} MB. Pisahkan atau ekspor '
        'bagian yang diperlukan saja.',
      );
    }
    return;
  }
  final Uint8List bytes;
  try {
    bytes = await file.readAsBytes();
  } on Object {
    if (context.mounted) showStatus(context, 'File tidak bisa dibaca.');
    return;
  }
  if (!context.mounted) return;
  await openImportBytes(
    context,
    fileName: file.name,
    bytes: bytes,
    updateTarget: updateTarget,
  );
}

/// Membaca [bytes] dengan dialog progres yang bisa dibatalkan.
Future<void> openImportBytes(
  BuildContext context, {
  required String fileName,
  required Uint8List bytes,
  ImportBatch? updateTarget,
}) async {
  final services = AppScope.of(context);
  final check = checkImportFile(fileName, bytes, pdfAndImages: true);
  if (check.format == ImportFormat.image) {
    await _openImage(
      context,
      fileName: fileName,
      bytes: bytes,
      updateTarget: updateTarget,
    );
    return;
  }
  if (!context.mounted) return;
  await _withProgress(
    context,
    label: 'Membaca $fileName…',
    task: () => ImportSession.open(
      fileName: fileName,
      bytes: bytes,
      clock: services.clock,
      repository: services.repository,
      deviceZone: services.deviceZone,
      tools: services.importTools,
    ),
    updateTarget: updateTarget,
  );
}

Future<void> _openImage(
  BuildContext context, {
  required String fileName,
  required Uint8List bytes,
  ImportBatch? updateTarget,
}) async {
  final services = AppScope.of(context);
  final adjust = await Navigator.of(context).push<ImageAdjustment>(
    MaterialPageRoute(
      settings: const RouteSettings(name: '/import/image'),
      builder: (_) => ImageAdjustScreen(fileName: fileName, bytes: bytes),
    ),
  );
  if (adjust == null || !context.mounted) return;
  await _withProgress(
    context,
    label: 'Membaca teks dari foto… (bisa beberapa detik)',
    task: () async {
      final png = await prepareImageForOcr(
        bytes,
        quarterTurns: adjust.quarterTurns,
        crop: adjust.crop,
      );
      return ImportSession.openImage(
        fileName: fileName,
        original: bytes,
        png: png,
        clock: services.clock,
        repository: services.repository,
        tools: services.importTools,
      );
    },
    updateTarget: updateTarget,
  );
}

/// Menjalankan [task] dengan dialog progres yang bisa dibatalkan, lalu
/// membuka layar Periksa file.
Future<void> _withProgress(
  BuildContext context, {
  required String label,
  required Future<ImportSession> Function() task,
  ImportBatch? updateTarget,
}) async {
  var cancelled = false;
  final navigator = Navigator.of(context);
  unawaited(
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 3),
              ),
              const SizedBox(width: 16),
              Expanded(child: Text(label)),
            ],
          ),
          actions: [
            TextButton(
              key: const Key('import-read-cancel'),
              onPressed: () {
                cancelled = true;
                Navigator.of(dialogContext).pop();
              },
              child: const Text('Batal'),
            ),
          ],
        ),
      ),
    ),
  );
  ImportSession? session;
  String? error;
  try {
    session = await task();
  } on ImportOpenException catch (e) {
    error = e.message;
  } on Object {
    error = 'File tidak bisa dibaca.';
  }
  if (cancelled) {
    session?.dispose();
    return; // hasil dibuang; tidak ada yang disimpan
  }
  navigator.pop(); // tutup dialog progres
  if (!context.mounted) return;
  if (error != null || session == null) {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.error_outline),
        title: const Text('File tidak bisa diimpor'),
        content: Text(error ?? 'File tidak bisa dibaca.'),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
    return;
  }
  session.updateTarget = updateTarget;
  final dup = session.duplicateOf;
  if (dup != null && updateTarget == null) {
    // File identik: tawarkan abaikan atau periksa, bukan menggandakan.
    final review = await confirmAction(
      context,
      title: 'File ini sudah pernah diimpor',
      message:
          'Isi file sama persis dengan kelompok "${dup.name}" '
          '(${IdFormat.date(dup.importedAt)}). Mengimpor lagi bisa membuat '
          'duplikat. Periksa sebagai pembaruan kelompok itu?',
      confirmLabel: 'Periksa',
      cancelLabel: 'Abaikan',
    );
    if (!review || !context.mounted) return;
    session.updateTarget = dup;
  }
  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/import/setup'),
      builder: (_) => ImportSetupScreen(session: session!),
    ),
  );
}

/// File contoh di dalam aplikasi (roster 14 hari, 3 nama).
Future<void> openSampleImport(BuildContext context) async {
  final services = AppScope.of(context);
  final sample = SampleRosterFile(services.clock);
  final session = ImportSession.fromSheets(
    fileName: SampleRosterFile.fileName,
    sheets: sample.toSheets(),
    clock: services.clock,
    repository: services.repository,
  );
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/import/setup'),
      builder: (_) => ImportSetupScreen(session: session),
    ),
  );
}
