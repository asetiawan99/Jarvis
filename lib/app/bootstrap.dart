import 'package:sqflite/sqflite.dart';

import '../data/db/agenda_database.dart';
import '../data/sqlite_agenda_repository.dart';
import '../data/sqlite_reminder_store.dart';
import '../domain/clock.dart';
import '../platform/local_notifications_gateway.dart';
import 'category_service.dart';
import 'reminder_service.dart';
import '../domain/widget_snapshot.dart';
import '../platform/home_widget_sink.dart';

/// Rakitan penyimpanan + penjadwal yang sama untuk aplikasi dan tugas latar.
class CoreServices {
  CoreServices._(this.db, this.repository, this.store, this.gateway);

  final Database db;
  final SqliteAgendaRepository repository;
  final SqliteReminderStore store;
  final LocalNotificationsGateway gateway;

  /// [background]: tugas latar memakai koneksi database sendiri agar
  /// penutupannya tidak menutup database aplikasi yang sedang dibuka.
  static Future<CoreServices> open(
    Clock clock, {
    bool background = false,
  }) async {
    final db = await AgendaDatabase.open(singleInstance: !background);
    final gateway = LocalNotificationsGateway();
    String zone = '';
    final repository = SqliteAgendaRepository(db, clock, zoneId: () => zone);
    final core = CoreServices._(
      db,
      repository,
      SqliteReminderStore(db),
      gateway,
    );
    zone = await gateway.currentZoneId().catchError((_) => '');
    // Nama/warna/kata kunci kategori dipakai tampilan, chat, impor, widget.
    await CategoryService(repository).load();
    return core;
  }

  ReminderService reminderService(
    Clock clock, {
    required bool Function() hideOnLockScreen,
    bool listen = true,
    AgendaWidgetSink? widget = const HomeWidgetSink(),
  }) => ReminderService(
    clock: clock,
    source: repository,
    store: store,
    gateway: gateway,
    hideOnLockScreen: hideOnLockScreen,
    repository: listen ? repository : null,
    widget: widget,
  );
}
