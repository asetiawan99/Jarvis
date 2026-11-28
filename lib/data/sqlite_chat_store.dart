import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../app/chat_controller.dart';

/// Riwayat chat lokal (PRD §11). Bisa dihapus tanpa menghapus agenda dan
/// bukan sumber data jadwal.
class SqliteChatStore implements ChatStore {
  SqliteChatStore(this._db);

  final Database _db;

  static const String _draftsKey = 'chat_drafts';

  @override
  Future<ChatTranscript?> load() async {
    final rows = await _db.query('chat_messages', orderBy: 'seq ASC');
    if (rows.isEmpty) return null;
    final draftRows = await _db.query(
      'app_state',
      where: 'key = ?',
      whereArgs: [_draftsKey],
    );
    return ChatTranscript(
      messages: [
        for (final r in rows)
          (jsonDecode(r['body']! as String) as Map).cast<String, Object?>(),
      ],
      drafts: draftRows.isEmpty
          ? const []
          : [
              for (final d
                  in jsonDecode(draftRows.first['value']! as String) as List)
                (d as Map).cast<String, Object?>(),
            ],
    );
  }

  @override
  Future<void> save(ChatTranscript transcript) async {
    await _db.transaction((txn) async {
      await txn.delete('chat_messages');
      final batch = txn.batch();
      for (final m in transcript.messages) {
        batch.insert('chat_messages', {'id': m['id'], 'body': jsonEncode(m)});
      }
      batch.insert('app_state', {
        'key': _draftsKey,
        'value': jsonEncode(transcript.drafts),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await batch.commit(noResult: true);
    });
  }
}
