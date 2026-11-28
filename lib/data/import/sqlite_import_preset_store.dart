import 'dart:convert';
import 'dart:math';

import 'package:sqflite/sqflite.dart';

import '../../domain/clock.dart';
import '../../domain/import/presets.dart';

class SqliteImportPresetStore implements ImportPresetStore {
  SqliteImportPresetStore(this._db, this._clock);

  final Database _db;
  final Clock _clock;
  final Random _random = Random();

  static ImportPreset _from(Map<String, Object?> r) => ImportPreset(
    id: r['id']! as String,
    name: r['name']! as String,
    kind: r['kind']! as String,
    body: (jsonDecode(r['body']! as String) as Map).cast<String, Object?>(),
    updatedAt: parseLocalKey(r['updated_at']! as String),
  );

  @override
  Future<List<ImportPreset>> list(String kind) async {
    final rows = await _db.query(
      'import_presets',
      where: 'kind = ?',
      whereArgs: [kind],
      orderBy: 'name COLLATE NOCASE',
    );
    return rows.map(_from).toList();
  }

  @override
  Future<ImportPreset> save({
    String? id,
    required String name,
    required String kind,
    required Map<String, Object?> body,
  }) async {
    final now = _clock.now();
    final p = ImportPreset(
      id:
          id ??
          'p${now.microsecondsSinceEpoch.toRadixString(36)}'
              '${_random.nextInt(1 << 20).toRadixString(36)}',
      name: name.trim(),
      kind: kind,
      body: body,
      updatedAt: now,
    );
    await _db.insert('import_presets', {
      'id': p.id,
      'name': p.name,
      'kind': p.kind,
      'body': jsonEncode(p.body),
      'updated_at': localKey(now),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    return p;
  }

  @override
  Future<void> delete(String id) =>
      _db.delete('import_presets', where: 'id = ?', whereArgs: [id]);
}
