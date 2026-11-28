import 'package:sqflite/sqflite.dart';

/// Skema SQLite Pengingat Pribadi (PRD §15). SQLite adalah sumber utama data.
///
/// Waktu kegiatan disimpan sebagai **jam lokal** (`yyyy-MM-ddTHH:mm:ss`) agar
/// jam kegiatan tetap sama saat zona HP berubah (PRD §8). Waktu pemicu
/// notifikasi disimpan sebagai instant (epoch ms) di tabel `triggers`.
abstract final class AgendaDatabase {
  static const String fileName = 'pengingat_pribadi.db';

  /// Naikkan setiap kali skema berubah dan tambahkan langkah di [_migrations].
  static const int schemaVersion = 1;

  /// Skema lengkap versi terbaru, dipakai untuk database baru.
  static const List<String> createStatements = [
    '''
    CREATE TABLE events (
      id TEXT PRIMARY KEY,
      title TEXT NOT NULL,
      category TEXT NOT NULL,
      note TEXT NOT NULL DEFAULT '',
      start_local TEXT NOT NULL,
      end_local TEXT,
      all_day INTEGER NOT NULL DEFAULT 0,
      repeat_freq TEXT NOT NULL,
      repeat_interval INTEGER NOT NULL DEFAULT 1,
      repeat_weekdays TEXT NOT NULL DEFAULT '',
      repeat_until TEXT,
      reminder TEXT NOT NULL,
      zone_label TEXT NOT NULL DEFAULT '',
      zone_id TEXT NOT NULL DEFAULT '',
      batch_id TEXT,
      revision INTEGER NOT NULL DEFAULT 1,
      materialized_until TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )''',
    '''
    CREATE TABLE occurrences (
      id TEXT PRIMARY KEY,
      event_id TEXT NOT NULL REFERENCES events(id) ON DELETE CASCADE,
      original_start TEXT NOT NULL,
      title TEXT NOT NULL,
      category TEXT NOT NULL,
      note TEXT NOT NULL DEFAULT '',
      start_local TEXT NOT NULL,
      end_local TEXT,
      all_day INTEGER NOT NULL DEFAULT 0,
      reminder TEXT NOT NULL,
      status TEXT NOT NULL,
      completed_at TEXT,
      snoozed_until TEXT,
      is_exception INTEGER NOT NULL DEFAULT 0,
      batch_id TEXT,
      updated_at TEXT NOT NULL
    )''',
    'CREATE INDEX occurrences_start ON occurrences(start_local)',
    'CREATE INDEX occurrences_event ON occurrences(event_id)',
    'CREATE INDEX occurrences_batch ON occurrences(batch_id)',
    '''
    CREATE TABLE import_batches (
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      source_name TEXT NOT NULL,
      format TEXT NOT NULL,
      imported_at TEXT NOT NULL,
      range_start TEXT NOT NULL,
      range_end TEXT NOT NULL,
      count INTEGER NOT NULL,
      status TEXT NOT NULL
    )''',
    // Apa yang sudah didaftarkan ke Android. Diselaraskan ulang oleh
    // ReminderService; satu baris per occurrence (identitas stabil).
    '''
    CREATE TABLE triggers (
      occurrence_id TEXT PRIMARY KEY,
      notification_id INTEGER NOT NULL UNIQUE,
      fire_at INTEGER NOT NULL,
      content_hash TEXT NOT NULL,
      exact INTEGER NOT NULL DEFAULT 0
    )''',
    '''
    CREATE TABLE chat_messages (
      seq INTEGER PRIMARY KEY AUTOINCREMENT,
      id TEXT NOT NULL UNIQUE,
      body TEXT NOT NULL
    )''',
    // Keadaan aplikasi kecil: zona terakhir, waktu rekonsiliasi, dll.
    'CREATE TABLE app_state (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
  ];

  /// Langkah migrasi: kunci = versi tujuan. Contoh untuk versi 2:
  /// `2: ['ALTER TABLE events ADD COLUMN color TEXT']`.
  static const Map<int, List<String>> _migrations = {};

  static Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  static Future<void> _onCreate(Database db, int version) async {
    final batch = db.batch();
    for (final sql in createStatements) {
      batch.execute(sql);
    }
    await batch.commit(noResult: true);
  }

  /// Menjalankan migrasi berurutan dalam transaksi yang dibuat sqflite.
  /// Gagal satu langkah berarti seluruh upgrade dibatalkan; data lama utuh.
  static Future<void> _onUpgrade(Database db, int from, int to) async {
    for (var v = from + 1; v <= to; v++) {
      final steps = _migrations[v];
      if (steps == null) {
        throw StateError('Migrasi ke versi $v tidak tersedia.');
      }
      for (final sql in steps) {
        await db.execute(sql);
      }
    }
  }

  static Future<void> _onDowngrade(Database db, int from, int to) {
    // Data dari versi aplikasi yang lebih baru tidak boleh dibaca diam-diam.
    throw StateError(
      'Database dibuat oleh versi aplikasi yang lebih baru ($from). '
      'Pasang versi terbaru untuk membukanya.',
    );
  }

  /// Opsi pembukaan yang sama untuk aplikasi, latar belakang, dan test.
  static OpenDatabaseOptions options({
    int version = schemaVersion,
    bool singleInstance = true,
  }) => OpenDatabaseOptions(
    version: version,
    singleInstance: singleInstance,
    onConfigure: _onConfigure,
    onCreate: _onCreate,
    onUpgrade: _onUpgrade,
    onDowngrade: _onDowngrade,
  );

  /// Membuka database aplikasi di direktori database bawaan Android.
  static Future<Database> open({DatabaseFactory? factory}) async {
    final f = factory ?? databaseFactory;
    final dir = await f.getDatabasesPath();
    return f.openDatabase('$dir/$fileName', options: options());
  }
}
