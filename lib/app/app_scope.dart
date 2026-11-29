import 'package:flutter/material.dart';

import '../data/settings_store.dart';
import '../domain/agenda_repository.dart';
import '../domain/clock.dart';
import '../domain/import/presets.dart';
import 'backup_port.dart';
import 'chat_controller.dart';
import 'import_session.dart';
import 'local_ai_controller.dart';
import 'reminder_controls.dart';
import 'reminder_service.dart';
import 'simulation.dart';

/// Layanan aplikasi yang dibagikan ke seluruh layar.
class AppServices {
  AppServices({
    required this.clock,
    required this.repository,
    required this.settings,
    SimulationController? simulation,
    ChatController? chat,
    this.reminders,
    this.controls,
    this.backup,
    ImportPresetStore? importPresets,
    this.importTools = const ImportTools(),
    this.localAi,
    GlobalKey<NavigatorState>? navigatorKey,
    GlobalKey<ScaffoldMessengerState>? messengerKey,
  }) : simulation = simulation ?? SimulationController(),
       chat = chat ?? ChatController(clock: clock, repository: repository),
       importPresets = importPresets ?? MemoryImportPresetStore(),
       navigatorKey = navigatorKey ?? GlobalKey<NavigatorState>(),
       messengerKey = messengerKey ?? GlobalKey<ScaffoldMessengerState>();

  final Clock clock;
  final AgendaRepository repository;
  final SettingsStore settings;
  final SimulationController simulation;
  final ChatController chat;

  /// Penjadwal notifikasi; null pada widget test tanpa platform.
  final ReminderService? reminders;

  /// Izin dan pengaturan sistem; null pada widget test.
  final ReminderControls? controls;

  /// Cadangan dan pulihkan; null bila penyimpanan bukan SQLite.
  final BackupPort? backup;

  /// Preset pemetaan impor (kode shift, kolom).
  final ImportPresetStore importPresets;

  /// Pembaca PDF dan OCR lokal.
  final ImportTools importTools;

  /// Pengaturan → AI Lokal (model Qwen); null pada test tanpa platform.
  final LocalAiController? localAi;

  /// ID zona IANA perangkat untuk konversi waktu ICS; kosong bila belum
  /// diketahui (pakai zona sistem).
  String get deviceZone => reminders?.status.zoneId ?? '';

  final GlobalKey<NavigatorState> navigatorKey;
  final GlobalKey<ScaffoldMessengerState> messengerKey;
}

class AppScope extends InheritedWidget {
  const AppScope({required this.services, required super.child, super.key});

  final AppServices services;

  static AppServices of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope tidak ditemukan.');
    return scope!.services;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) => oldWidget.services != services;
}
