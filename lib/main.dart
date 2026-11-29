import 'dart:async';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart' show pdfrxFlutterInitialize;
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/app_scope.dart';
import 'app/bootstrap.dart';
import 'app/category_service.dart';
import 'app/chat_controller.dart';
import 'app/import_session.dart';
import 'app/licenses.dart';
import 'app/local_ai_chat_model.dart';
import 'app/local_ai_controller.dart';
import 'app/notification_responder.dart';
import 'data/ai/http_model_downloader.dart';
import 'data/ai/io_model_files.dart';
import 'data/ai/prefs_ai_store.dart';
import 'data/backup_service.dart';
import 'data/import/pdf_reader.dart';
import 'data/import/sqlite_import_preset_store.dart';
import 'data/settings_store.dart';
import 'data/sqlite_chat_store.dart';
import 'domain/clock.dart';
import 'platform/background.dart';
import 'platform/device_storage.dart';
import 'platform/llamadart_runtime.dart';
import 'platform/platform_reminder_controls.dart';
import 'platform/tesseract_ocr_engine.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerExtraLicenses();
  await pdfrxFlutterInitialize();
  final prefs = await SharedPreferences.getInstance();
  const clock = SystemClock();
  final settings = SettingsStore(prefs);
  final core = await CoreServices.open(clock);
  final reminders = core.reminderService(
    clock,
    hideOnLockScreen: () => settings.hideOnLockScreen,
  );
  final chatStore = SqliteChatStore(core.db);
  // AI lokal: file model di penyimpanan internal (di luar APK). Unduhan
  // hanya atas tindakan pengguna; tanpa model, chat memakai pola/formulir.
  const storage = DeviceStorage();
  final localAi = LocalAiController(
    files: IoModelFiles(
      baseDir: getApplicationSupportDirectory,
      freeBytesOf: storage.freeBytes,
      nativeSha256: storage.sha256,
    ),
    downloader: HttpModelDownloader(),
    runtime: LlamadartRuntime(),
    prefs: PrefsAiStore(prefs),
  );
  await localAi.init();
  final services = AppServices(
    clock: clock,
    repository: core.repository,
    settings: settings,
    chat: ChatController(
      clock: clock,
      repository: core.repository,
      store: chatStore,
      model: LocalAiChatModel(localAi),
    ),
    reminders: reminders,
    localAi: localAi,
    controls: PlatformReminderControls(core.gateway),
    importPresets: SqliteImportPresetStore(core.db, clock),
    importTools: ImportTools(
      pdf: const PdfrxReader(),
      ocr: TesseractOcrEngine(),
    ),
    backup: BackupService(
      db: core.db,
      clock: clock,
      settings: settings,
      afterRestore: () async {
        await reminders.cancelAll();
        await CategoryService(core.repository).load();
        core.repository.reload();
        await reminders.reconcile();
      },
    ),
  );
  final responder = NotificationResponder(
    clock: clock,
    repository: core.repository,
    navigatorKey: services.navigatorKey,
    messengerKey: services.messengerKey,
  );

  final launch = await core.gateway.initialize(
    onResponse: (r) =>
        unawaited(responder.handle(actionId: r.actionId, payload: r.payload)),
  );
  await services.chat.restore();
  runApp(JarvisApp(services: services));

  // Setelah UI tampil: selaraskan jadwal dan daftarkan tugas latar.
  unawaited(reminders.reconcile());
  unawaited(BackgroundReconcile.register().catchError((Object _) {}));
  final response = launch?.notificationResponse;
  if (launch?.didNotificationLaunchApp ?? false) {
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(
        responder.handle(
          actionId: response?.actionId,
          payload: response?.payload,
        ),
      ),
    );
  }
}
