import 'package:flutter/material.dart';

import '../domain/models.dart';
import '../presentation/screens/backup/backup_screen.dart';
import '../presentation/screens/chat/chat_screen.dart';
import '../presentation/screens/debug/debug_screen.dart';
import '../presentation/screens/detail/event_detail_screen.dart';
import '../presentation/screens/form/event_form_screen.dart';
import '../presentation/screens/import/import_batch_screen.dart';
import '../presentation/screens/import/import_pick_screen.dart';
import '../presentation/screens/model/local_model_screen.dart';
import '../presentation/screens/readiness/reminder_readiness_screen.dart';

/// Navigasi ke layar penuh. Dock otomatis tersembunyi karena layar ini
/// berada di atas shell (PRD §6).
abstract final class AppRoutes {
  static Route<T> _route<T>(String name, Widget page) => MaterialPageRoute<T>(
    settings: RouteSettings(name: name),
    builder: (_) => page,
  );

  static Future<void> openChat(BuildContext context) =>
      Navigator.of(context).push(_route('/chat', const ChatScreen()));

  static Future<void> openDetail(BuildContext context, String occurrenceId) =>
      Navigator.of(
        context,
      ).push(_route('/detail', EventDetailScreen(occurrenceId: occurrenceId)));

  /// Formulir tambah. [initialDate] mengisi tanggal awal.
  static Future<void> openCreate(
    BuildContext context, {
    DateTime? initialDate,
  }) => Navigator.of(context)
      .push(_route('/form', EventFormScreen.create(initialDate: initialDate)));

  static Future<void> openEdit(BuildContext context, Occurrence occurrence) =>
      Navigator.of(context)
          .push(_route('/form', EventFormScreen.edit(occurrence: occurrence)));

  /// Mengubah draf chat tanpa menyimpan; hasilnya kembali ke chat.
  static Future<EventSpec?> editDraft(BuildContext context, EventSpec spec) =>
      Navigator.of(context)
          .push<EventSpec>(_route('/form', EventFormScreen.draft(spec: spec)));

  static Future<void> openImport(BuildContext context) =>
      Navigator.of(context).push(_route('/import', const ImportPickScreen()));

  static Future<void> openImportBatch(BuildContext context, String batchId) =>
      Navigator.of(context)
          .push(_route('/import/batch', ImportBatchScreen(batchId: batchId)));

  static Future<void> openLocalModel(BuildContext context) =>
      Navigator.of(context).push(_route('/model', const LocalModelScreen()));

  static Future<void> openReadiness(BuildContext context) =>
      Navigator.of(context)
          .push(_route('/readiness', const ReminderReadinessScreen()));

  static Future<void> openBackup(BuildContext context) =>
      Navigator.of(context).push(_route('/backup', const BackupScreen()));

  static Future<void> openDebug(BuildContext context) =>
      Navigator.of(context).push(_route('/debug', const DebugScreen()));
}
