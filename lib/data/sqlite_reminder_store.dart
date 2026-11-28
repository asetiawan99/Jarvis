import 'package:sqflite/sqflite.dart';

import '../domain/reminder_planner.dart';
import '../domain/reminder_ports.dart';

/// Tabel `triggers` dan `app_state` di database aplikasi.
class SqliteReminderStore implements ReminderStore {
  SqliteReminderStore(this._db);

  final Database _db;

  @override
  Future<List<ScheduledReminder>> loadScheduled() async {
    final rows = await _db.query('triggers', orderBy: 'fire_at ASC');
    return [
      for (final r in rows)
        ScheduledReminder(
          occurrenceId: r['occurrence_id']! as String,
          notificationId: r['notification_id']! as int,
          fireAtMs: r['fire_at']! as int,
          contentHash: r['content_hash']! as String,
          exact: r['exact'] == 1,
        ),
    ];
  }

  @override
  Future<void> applyScheduled({
    required Iterable<String> removedOccurrenceIds,
    required Iterable<ScheduledReminder> upserts,
  }) async {
    await _db.transaction((txn) async {
      final batch = txn.batch();
      for (final id in removedOccurrenceIds) {
        batch.delete('triggers', where: 'occurrence_id = ?', whereArgs: [id]);
      }
      for (final u in upserts) {
        batch.insert('triggers', {
          'occurrence_id': u.occurrenceId,
          'notification_id': u.notificationId,
          'fire_at': u.fireAtMs,
          'content_hash': u.contentHash,
          'exact': u.exact ? 1 : 0,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
    });
  }

  /// Menghapus seluruh catatan pemicu (setelah pemulihan cadangan).
  Future<void> clearScheduled() => _db.delete('triggers');

  @override
  Future<String?> readState(String key) async {
    final rows = await _db.query(
      'app_state',
      where: 'key = ?',
      whereArgs: [key],
    );
    return rows.isEmpty ? null : rows.first['value']! as String;
  }

  @override
  Future<void> writeState(String key, String? value) async {
    if (value == null) {
      await _db.delete('app_state', where: 'key = ?', whereArgs: [key]);
    } else {
      await _db.insert('app_state', {
        'key': key,
        'value': value,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }
}
