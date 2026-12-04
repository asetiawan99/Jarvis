import 'package:sqflite/sqflite.dart';

import '../../domain/category_catalog.dart';
import '../../domain/models.dart';

/// Skema SQLite RITME (PRD §15). SQLite adalah sumber utama data.
///
/// Waktu kegiatan disimpan sebagai **jam lokal** (`yyyy-MM-ddTHH:mm:ss`) agar
/// jam kegiatan tetap sama saat zona HP berubah (PRD §8). Waktu pemicu
/// notifikasi disimpan sebagai instant (epoch ms) di tabel `triggers`.
abstract final class AgendaDatabase {
  static const String fileName = 'pengingat_pribadi.db';

  /// Naikkan setiap kali skema berubah dan tambahkan langkah di [_migrations].
  static const int schemaVersion = 4;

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
      alert TEXT NOT NULL DEFAULT 'notification',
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
      alert TEXT NOT NULL DEFAULT 'notification',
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
      status TEXT NOT NULL,
      file_hash TEXT,
      source_detail TEXT NOT NULL DEFAULT ''
    )''',
    ..._v2Tables,
    ..._v3Tables,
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

  /// Tabel baru di skema versi 2 (Tahap C: impor).
  static const List<String> _v2Tables = [
    // Catatan sumber setiap kegiatan hasil impor: dipakai deteksi file
    // identik, pembaruan kelompok (diff), dan perlindungan edit pengguna.
    '''
    CREATE TABLE import_records (
      batch_id TEXT NOT NULL,
      source_key TEXT NOT NULL,
      location TEXT NOT NULL,
      event_id TEXT NOT NULL,
      spec TEXT NOT NULL,
      PRIMARY KEY (batch_id, source_key)
    )''',
    'CREATE INDEX import_batches_hash ON import_batches(file_hash)',
    // Preset pemetaan (kode shift, kolom) yang bisa diedit pengguna.
    '''
    CREATE TABLE import_presets (
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      kind TEXT NOT NULL,
      body TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )''',
  ];

  /// Tabel baru di skema versi 3 (kategori yang bisa diubah pengguna,
  /// keputusan 30 Nov 2026). Kategori bawaan diisi oleh [seedCategories].
  static const List<String> _v3Tables = [
    '''
    CREATE TABLE categories (
      id TEXT PRIMARY KEY,
      label TEXT NOT NULL,
      color INTEGER NOT NULL,
      icon TEXT NOT NULL,
      keywords TEXT NOT NULL DEFAULT '',
      alert TEXT NOT NULL DEFAULT 'notification',
      sort INTEGER NOT NULL DEFAULT 0
    )''',
  ];

  /// Langkah migrasi: kunci = versi tujuan.
  static const Map<int, List<String>> _migrations = {
    2: [
      'ALTER TABLE import_batches ADD COLUMN file_hash TEXT',
      'ALTER TABLE import_batches ADD COLUMN source_detail TEXT NOT NULL '
          "DEFAULT ''",
      ..._v2Tables,
    ],
    // v4: nama bawaan "Agenda Yayan" dikoreksi menjadi "Agenda Yayasan"
    // (hanya bila pengguna belum mengubahnya sendiri).
    4: [
      "UPDATE categories SET label = 'Agenda Yayasan', keywords = "
          "'yayasan,yys' WHERE id = 'agenda_yayan' AND label = 'Agenda Yayan'",
    ],
    3: [
      "ALTER TABLE events ADD COLUMN alert TEXT NOT NULL DEFAULT 'notification'",
      'ALTER TABLE occurrences ADD COLUMN alert TEXT NOT NULL '
          "DEFAULT 'notification'",
      ..._v3Tables,
    ],
  };

  /// Mengisi kategori bawaan bila tabel kategori masih kosong.
  static Future<void> seedCategories(DatabaseExecutor db) async {
    final count = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM categories'),
    );
    if ((count ?? 0) > 0) return;
    for (final c in defaultCategories) {
      await db.insert('categories', categoryRow(c));
    }
  }

  static Map<String, Object?> categoryRow(CategoryInfo c) => {
    'id': c.id,
    'label': c.label,
    'color': c.color,
    'icon': c.icon,
    'keywords': c.keywords.join(','),
    'alert': c.alert.name,
    'sort': c.sort,
  };

  static CategoryInfo categoryFrom(Map<String, Object?> r) => CategoryInfo(
    id: r['id']! as String,
    label: r['label']! as String,
    color: r['color']! as int,
    icon: r['icon']! as String,
    keywords: (r['keywords']! as String)
        .split(',')
        .map((k) => k.trim())
        .where((k) => k.isNotEmpty)
        .toList(),
    alert: AlertType.values.asNameMap()[r['alert']] ?? AlertType.notification,
    sort: r['sort']! as int,
  );

  /// Skema versi 1 (Tahap B), dipertahankan untuk test migrasi.
  static const List<String> createStatementsV1 = [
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
    'CREATE TABLE app_state (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
  ];

  static Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  static Future<void> _onCreate(Database db, int version) async {
    final batch = db.batch();
    for (final sql in createStatements) {
      batch.execute(sql);
    }
    await batch.commit(noResult: true);
    await seedCategories(db);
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
    if (from < 3) await seedCategories(db);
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
  ///
  /// [singleInstance] harus `false` untuk isolate latar (WorkManager):
  /// sqflite Android berbagi satu koneksi per path di seluruh proses untuk
  /// pembukaan single instance, sehingga `close()` dari isolate latar ikut
  /// menutup database aplikasi yang sedang terbuka ("database_closed").
  static Future<Database> open({
    DatabaseFactory? factory,
    bool singleInstance = true,
  }) async {
    final f = factory ?? databaseFactory;
    final dir = await f.getDatabasesPath();
    return f.openDatabase(
      '$dir/$fileName',
      options: options(singleInstance: singleInstance),
    );
  }
}
