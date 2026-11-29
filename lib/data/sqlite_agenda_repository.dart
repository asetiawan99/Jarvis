import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:sqflite/sqflite.dart';

import '../domain/agenda_repository.dart';
import 'db/agenda_database.dart';
import '../domain/category_catalog.dart';
import '../domain/clock.dart';
import '../domain/import_models.dart';
import '../domain/models.dart';
import '../domain/recurrence.dart';
import '../domain/reminder_ports.dart';
import '../domain/spec_json.dart';

/// Repository agenda yang menyimpan data di SQLite (PRD §15).
///
/// Perilakunya sama dengan repository memori Tahap A (diuji dengan test
/// kontrak yang sama), tetapi data bertahan setelah aplikasi ditutup.
/// Setiap perubahan berjalan dalam satu transaksi.
class SqliteAgendaRepository extends ChangeNotifier
    implements AgendaRepository, ReminderSource {
  SqliteAgendaRepository(
    this._db,
    this._clock, {
    String Function()? zoneId,
    Random? random,
  }) : _zoneId = zoneId ?? (() => ''),
       _random = random ?? Random();

  final Database _db;
  final Clock _clock;
  final String Function() _zoneId;
  final Random _random;
  int _counter = 0;

  /// Kemunculan berulang dimaterialisasi sampai sekian hari ke depan dan
  /// diperpanjang bergulir lewat [extendHorizon].
  static const int horizonDays = 366;

  Database get database => _db;

  @override
  bool get isSampleData => false;

  @override
  void reload() => notifyListeners();

  /// ID unik lintas sesi aplikasi.
  String _newId(String prefix) {
    final t = _clock.now().microsecondsSinceEpoch.toRadixString(36);
    final r = _random.nextInt(1 << 30).toRadixString(36);
    return '$prefix$t${(_counter++).toRadixString(36)}$r';
  }

  DateTime get _horizon {
    final now = _clock.now();
    return DateTime(now.year, now.month, now.day + horizonDays);
  }

  String get _nowKey => localKey(_clock.now());

  // ------------------------------------------------------------- mapping

  static Map<String, Object?> _eventRow(Event e, String now) {
    final s = e.spec;
    return {
      'id': e.id,
      'title': s.title,
      'category': s.category.name,
      'note': s.note,
      'start_local': localKey(s.start),
      'end_local': s.end == null ? null : localKey(s.end!),
      'all_day': s.allDay ? 1 : 0,
      'repeat_freq': s.repeat.frequency.name,
      'repeat_interval': s.repeat.interval,
      'repeat_weekdays': (s.repeat.weekdays.toList()..sort()).join(','),
      'repeat_until': s.repeat.until == null ? null : localKey(s.repeat.until!),
      'reminder': s.reminder.name,
      'alert': s.alert.name,
      'zone_label': s.zoneLabel,
      'batch_id': e.batchId,
      'revision': e.revision,
      'updated_at': now,
    };
  }

  static Event _eventFrom(Map<String, Object?> r) {
    final weekdays = (r['repeat_weekdays']! as String)
        .split(',')
        .where((x) => x.isNotEmpty)
        .map(int.parse)
        .toSet();
    final until = r['repeat_until'] as String?;
    final end = r['end_local'] as String?;
    return Event(
      id: r['id']! as String,
      revision: r['revision']! as int,
      batchId: r['batch_id'] as String?,
      spec: EventSpec(
        title: r['title']! as String,
        category: Category.byId(r['category']! as String),
        note: r['note']! as String,
        start: parseLocalKey(r['start_local']! as String),
        end: end == null ? null : parseLocalKey(end),
        allDay: r['all_day'] == 1,
        repeat: RepeatRule(
          frequency: RepeatFrequency.values.byName(r['repeat_freq']! as String),
          interval: r['repeat_interval']! as int,
          weekdays: weekdays,
          until: until == null ? null : parseLocalKey(until),
        ),
        reminder: ReminderOption.values.byName(r['reminder']! as String),
        zoneLabel: r['zone_label']! as String,
        alert: _alertOf(r['alert']),
      ),
    );
  }

  static AlertType _alertOf(Object? v) =>
      AlertType.values.asNameMap()[v] ?? AlertType.notification;

  static Map<String, Object?> _occurrenceRow(Occurrence o, String now) {
    final d = o.details;
    return {
      'id': o.id,
      'event_id': o.eventId,
      'original_start': localKey(o.originalStart),
      'title': d.title,
      'category': d.category.name,
      'note': d.note,
      'start_local': localKey(d.start),
      'end_local': d.end == null ? null : localKey(d.end!),
      'all_day': d.allDay ? 1 : 0,
      'reminder': d.reminder.name,
      'alert': d.alert.name,
      'status': o.status.name,
      'completed_at': o.completedAt == null ? null : localKey(o.completedAt!),
      'snoozed_until': o.snoozedUntil == null
          ? null
          : localKey(o.snoozedUntil!),
      'is_exception': o.isException ? 1 : 0,
      'batch_id': o.batchId,
      'updated_at': now,
    };
  }

  /// Occurrence dari baris tabel + aturan ulang event induknya.
  static Occurrence _occurrenceFrom(Map<String, Object?> r, Event event) {
    final end = r['end_local'] as String?;
    final completed = r['completed_at'] as String?;
    final snoozed = r['snoozed_until'] as String?;
    return Occurrence(
      id: r['id']! as String,
      eventId: r['event_id']! as String,
      originalStart: parseLocalKey(r['original_start']! as String),
      details: EventSpec(
        title: r['title']! as String,
        category: Category.byId(r['category']! as String),
        note: r['note']! as String,
        start: parseLocalKey(r['start_local']! as String),
        end: end == null ? null : parseLocalKey(end),
        allDay: r['all_day'] == 1,
        repeat: event.spec.repeat,
        reminder: ReminderOption.values.byName(r['reminder']! as String),
        zoneLabel: event.spec.zoneLabel,
        alert: _alertOf(r['alert']),
      ),
      status: OccurrenceStatus.values.byName(r['status']! as String),
      completedAt: completed == null ? null : parseLocalKey(completed),
      snoozedUntil: snoozed == null ? null : parseLocalKey(snoozed),
      batchId: r['batch_id'] as String?,
      isException: r['is_exception'] == 1,
    );
  }

  Future<List<Occurrence>> _withEvents(
    DatabaseExecutor ex,
    List<Map<String, Object?>> rows,
  ) async {
    if (rows.isEmpty) return const [];
    final ids = {for (final r in rows) r['event_id']! as String}.toList();
    final events = <String, Event>{};
    // SQLite membatasi jumlah parameter; ambil per potongan.
    for (var i = 0; i < ids.length; i += 500) {
      final chunk = ids.sublist(i, min(i + 500, ids.length));
      final eRows = await ex.query(
        'events',
        where: 'id IN (${List.filled(chunk.length, '?').join(',')})',
        whereArgs: chunk,
      );
      for (final e in eRows) {
        final ev = _eventFrom(e);
        events[ev.id] = ev;
      }
    }
    return [
      for (final r in rows)
        if (events[r['event_id']] != null)
          _occurrenceFrom(r, events[r['event_id']]!),
    ];
  }

  // --------------------------------------------------------------- query

  @override
  Future<List<Occurrence>> occurrencesBetween(
    DateTime from,
    DateTime to,
  ) async {
    final rows = await _db.query(
      'occurrences',
      where: 'start_local >= ? AND start_local < ? AND status != ?',
      whereArgs: [
        localKey(from),
        localKey(to),
        OccurrenceStatus.dibatalkan.name,
      ],
      orderBy: 'all_day DESC, start_local ASC',
    );
    return _withEvents(_db, rows);
  }

  /// Kemunculan aktif yang punya waktu pengingat pada rentang tertentu.
  /// Dipakai ReminderService untuk menyusun jadwal notifikasi.
  @override
  Future<List<Occurrence>> activeBetween(DateTime from, DateTime to) async {
    final rows = await _db.query(
      'occurrences',
      where:
          '((start_local >= ? AND start_local < ?) OR '
          '(snoozed_until IS NOT NULL AND snoozed_until >= ? AND '
          'snoozed_until < ?)) AND status = ?',
      whereArgs: [
        localKey(from),
        localKey(to),
        localKey(from),
        localKey(to),
        OccurrenceStatus.aktif.name,
      ],
      orderBy: 'start_local ASC',
    );
    return _withEvents(_db, rows);
  }

  @override
  Future<Occurrence?> occurrence(String id) async {
    final o = await _occurrenceAny(_db, id);
    if (o == null || o.status == OccurrenceStatus.dibatalkan) return null;
    return o;
  }

  /// Termasuk yang dibatalkan; dipakai ReminderService.
  @override
  Future<Occurrence?> occurrenceAnyStatus(String id) => _occurrenceAny(_db, id);

  Future<Occurrence?> _occurrenceAny(DatabaseExecutor ex, String id) async {
    final rows = await ex.query(
      'occurrences',
      where: 'id = ?',
      whereArgs: [id],
    );
    final list = await _withEvents(ex, rows);
    return list.isEmpty ? null : list.first;
  }

  @override
  Future<Event?> event(String id) => _event(_db, id);

  Future<Event?> _event(DatabaseExecutor ex, String id) async {
    final rows = await ex.query('events', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : _eventFrom(rows.first);
  }

  Future<Occurrence> _require(DatabaseExecutor ex, String id) async {
    final o = await _occurrenceAny(ex, id);
    if (o == null) throw StateError('Kegiatan tidak ditemukan.');
    return o;
  }

  // --------------------------------------------------------------- write

  static void _validate(EventSpec spec) {
    final validation = validateSpec(spec);
    if (!validation.isValid) {
      throw ArgumentError(validation.errors.values.first);
    }
  }

  @override
  Future<Occurrence> createEvent(EventSpec spec, {String? batchId}) async {
    _validate(spec);
    final first = await _db.transaction(
      (txn) => _create(txn, spec, batchId: batchId),
    );
    notifyListeners();
    return first;
  }

  Future<Occurrence> _create(
    Transaction txn,
    EventSpec spec, {
    String? batchId,
  }) async {
    final now = _nowKey;
    final event = Event(
      id: _newId('e'),
      spec: spec.copyWith(title: spec.title.trim()),
      batchId: batchId,
    );
    await txn.insert('events', {
      ..._eventRow(event, now),
      'zone_id': _zoneId(),
      'created_at': now,
    });
    final created = await _materialize(txn, event);
    if (created.isNotEmpty) return created.first;
    // Mulai di luar horizon (mis. tanggal akhir pengulangan sebelum mulai
    // tidak lolos validasi; ini hanya jaring pengaman).
    final single = _occurrenceAt(event, event.spec.start);
    await txn.insert('occurrences', _occurrenceRow(single, now));
    return single;
  }

  Occurrence _occurrenceAt(Event event, DateTime start) {
    final spec = event.spec;
    final duration = spec.end?.difference(spec.start);
    return Occurrence(
      id: '${event.id}@${localKey(start)}',
      eventId: event.id,
      originalStart: start,
      details: spec.copyWith(
        start: start,
        end: duration == null ? null : start.add(duration),
        clearEnd: duration == null,
      ),
      batchId: event.batchId,
    );
  }

  /// Menyimpan kemunculan [event] yang belum ada, dari [from] sampai horizon.
  Future<List<Occurrence>> _materialize(
    Transaction txn,
    Event event, {
    DateTime? from,
  }) async {
    final spec = event.spec;
    final horizon = _horizon;
    // Kegiatan tunggal selalu punya satu kemunculan, berapa pun jauhnya.
    final starts = spec.repeat.isRepeating
        ? expandStarts(spec.start, spec.repeat, horizon: horizon)
        : [spec.start];
    final now = _nowKey;
    final result = <Occurrence>[];
    final batch = txn.batch();
    for (final s in starts) {
      if (from != null && s.isBefore(from)) continue;
      final o = _occurrenceAt(event, s);
      batch.insert(
        'occurrences',
        _occurrenceRow(o, now),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
      result.add(o);
    }
    final inserted = await batch.commit();
    await txn.update(
      'events',
      {'materialized_until': localKey(horizon)},
      where: 'id = ?',
      whereArgs: [event.id],
    );
    // Hanya yang benar-benar baru (id yang sudah ada diabaikan).
    return [
      for (var i = 0; i < result.length; i++)
        if (inserted[i] is int && (inserted[i]! as int) > 0) result[i],
    ];
  }

  @override
  Future<void> extendHorizon() async {
    final horizonKey = localKey(_horizon);
    final rows = await _db.query(
      'events',
      where:
          "repeat_freq != 'none' AND "
          '(materialized_until IS NULL OR materialized_until < ?)',
      whereArgs: [horizonKey],
    );
    if (rows.isEmpty) return;
    await _db.transaction((txn) async {
      for (final r in rows) {
        final event = _eventFrom(r);
        final until = r['materialized_until'] as String?;
        await _materialize(
          txn,
          event,
          from: until == null ? null : parseLocalKey(until),
        );
      }
    });
    notifyListeners();
  }

  @override
  Future<void> updateEvent(
    String occurrenceId,
    EventSpec spec,
    EditScope scope,
  ) async {
    _validate(spec);
    await _db.transaction((txn) async {
      final target = await _require(txn, occurrenceId);
      final event = (await _event(txn, target.eventId))!;
      final now = _nowKey;
      if (!event.spec.repeat.isRepeating) {
        // Kegiatan tunggal: perbarui event lalu bangun ulang kemunculannya.
        final updated = event.copyWith(
          spec: spec,
          revision: event.revision + 1,
        );
        await txn.update(
          'events',
          _eventRow(updated, now),
          where: 'id = ?',
          whereArgs: [event.id],
        );
        await txn.delete(
          'occurrences',
          where: 'id = ?',
          whereArgs: [occurrenceId],
        );
        final created = await _materialize(txn, updated);
        if (target.isDone && created.isNotEmpty) {
          await txn.update(
            'occurrences',
            {
              'status': OccurrenceStatus.selesai.name,
              'completed_at': localKey(target.completedAt ?? _clock.now()),
            },
            where: 'id = ?',
            whereArgs: [created.first.id],
          );
        }
        return;
      }
      if (scope == EditScope.thisOccurrence) {
        // Pengecualian satu kemunculan; rangkaian lain tidak berubah.
        final changed = target.copyWith(
          details: spec.copyWith(repeat: target.details.repeat),
          isException: true,
          clearSnooze: true,
        );
        await txn.update(
          'occurrences',
          _occurrenceRow(changed, now),
          where: 'id = ?',
          whereArgs: [occurrenceId],
        );
        return;
      }
      // Seluruh rangkaian: hanya kemunculan belum selesai mulai dari target
      // yang diganti. Riwayat selesai dipertahankan (PRD §9).
      final updated = event.copyWith(spec: spec, revision: event.revision + 1);
      await txn.update(
        'events',
        _eventRow(updated, now),
        where: 'id = ?',
        whereArgs: [event.id],
      );
      await txn.delete(
        'occurrences',
        where: 'event_id = ? AND status != ? AND original_start >= ?',
        whereArgs: [
          event.id,
          OccurrenceStatus.selesai.name,
          localKey(target.originalStart),
        ],
      );
      await _materialize(txn, updated, from: spec.start);
    });
    notifyListeners();
  }

  @override
  Future<int> deleteEvent(String occurrenceId, EditScope scope) async {
    final removed = await _db.transaction((txn) async {
      final target = await _require(txn, occurrenceId);
      final now = _nowKey;
      if (scope == EditScope.thisOccurrence) {
        return txn.update(
          'occurrences',
          {'status': OccurrenceStatus.dibatalkan.name, 'updated_at': now},
          where: 'id = ?',
          whereArgs: [occurrenceId],
        );
      }
      return txn.update(
        'occurrences',
        {'status': OccurrenceStatus.dibatalkan.name, 'updated_at': now},
        where: 'event_id = ? AND status = ? AND original_start >= ?',
        whereArgs: [
          target.eventId,
          OccurrenceStatus.aktif.name,
          localKey(target.originalStart),
        ],
      );
    });
    notifyListeners();
    return removed;
  }

  @override
  Future<void> markDone(String occurrenceId) async {
    final changed = await _db.transaction((txn) async {
      final o = await _require(txn, occurrenceId);
      if (!o.isActive) return false; // idempoten: cegah double tap
      await txn.update(
        'occurrences',
        {
          'status': OccurrenceStatus.selesai.name,
          'completed_at': _nowKey,
          'snoozed_until': null,
          'updated_at': _nowKey,
        },
        where: 'id = ?',
        whereArgs: [occurrenceId],
      );
      return true;
    });
    if (changed) notifyListeners();
  }

  @override
  Future<void> undoDone(String occurrenceId) async {
    final changed = await _db.transaction((txn) async {
      final o = await _require(txn, occurrenceId);
      if (!o.isDone) return false;
      await txn.update(
        'occurrences',
        {
          'status': OccurrenceStatus.aktif.name,
          'completed_at': null,
          'updated_at': _nowKey,
        },
        where: 'id = ?',
        whereArgs: [occurrenceId],
      );
      return true;
    });
    if (changed) notifyListeners();
  }

  @override
  Future<void> snooze(String occurrenceId, DateTime until) async {
    await _db.transaction((txn) async {
      final o = await _require(txn, occurrenceId);
      if (!o.isActive) {
        throw StateError('Hanya kegiatan aktif yang bisa ditunda.');
      }
      await txn.update(
        'occurrences',
        {'snoozed_until': localKey(until), 'updated_at': _nowKey},
        where: 'id = ?',
        whereArgs: [occurrenceId],
      );
    });
    notifyListeners();
  }

  // --------------------------------------------------------------- impor

  static ImportBatch _batchFrom(Map<String, Object?> r) => ImportBatch(
    id: r['id']! as String,
    name: r['name']! as String,
    sourceName: r['source_name']! as String,
    format: ImportFormat.values.byName(r['format']! as String),
    importedAt: parseLocalKey(r['imported_at']! as String),
    rangeStart: parseLocalKey(r['range_start']! as String),
    rangeEnd: parseLocalKey(r['range_end']! as String),
    count: r['count']! as int,
    status: BatchStatus.values.byName(r['status']! as String),
    fileHash: r['file_hash'] as String?,
    sourceDetail: (r['source_detail'] as String?) ?? '',
  );

  static Map<String, Object?> _batchRow(ImportBatch b) => {
    'id': b.id,
    'name': b.name,
    'source_name': b.sourceName,
    'format': b.format.name,
    'imported_at': localKey(b.importedAt),
    'range_start': localKey(b.rangeStart),
    'range_end': localKey(b.rangeEnd),
    'count': b.count,
    'status': b.status.name,
    'file_hash': b.fileHash,
    'source_detail': b.sourceDetail,
  };

  @override
  Future<List<ImportBatch>> importBatches() async {
    final rows = await _db.query('import_batches', orderBy: 'imported_at DESC');
    return rows.map(_batchFrom).toList();
  }

  @override
  Future<ImportBatch?> importBatch(String batchId) async {
    final rows = await _db.query(
      'import_batches',
      where: 'id = ?',
      whereArgs: [batchId],
    );
    return rows.isEmpty ? null : _batchFrom(rows.first);
  }

  @override
  Future<List<Occurrence>> batchOccurrences(String batchId) async {
    final rows = await _db.query(
      'occurrences',
      where: 'batch_id = ?',
      whereArgs: [batchId],
      orderBy: 'start_local ASC',
    );
    return _withEvents(_db, rows);
  }

  @override
  Future<ImportBatch> commitImport(ImportPlan plan) async {
    if (plan.candidates.isEmpty && plan.removedSourceKeys.isEmpty) {
      throw ArgumentError('Tidak ada kandidat yang dipilih.');
    }
    // Validasi seluruh kandidat dulu: gagal satu, tidak ada yang tersimpan.
    for (final c in plan.candidates) {
      final v = validateSpec(c.spec);
      if (!v.isValid) {
        throw ArgumentError('${c.sourceLocation}: ${v.errors.values.first}');
      }
    }
    final batch = await _db.transaction((txn) async {
      final now = _clock.now();
      final String batchId;
      ImportBatch? existing;
      if (plan.isUpdate) {
        batchId = plan.updateBatchId!;
        final rows = await txn.query(
          'import_batches',
          where: 'id = ?',
          whereArgs: [batchId],
        );
        if (rows.isEmpty) throw StateError('Kelompok impor tidak ditemukan.');
        existing = _batchFrom(rows.first);
      } else {
        batchId = _newId('b');
      }
      final records = {
        for (final r in await txn.query(
          'import_records',
          where: 'batch_id = ?',
          whereArgs: [batchId],
        ))
          r['source_key']! as String: r,
      };
      final replace =
          plan.isUpdate && plan.updateMode == BatchUpdateMode.replaceUnfinished;

      Future<void> cancelEvent(String eventId) => txn.update(
        'occurrences',
        {
          'status': OccurrenceStatus.dibatalkan.name,
          'updated_at': localKey(now),
        },
        where: 'event_id = ? AND status = ?',
        whereArgs: [eventId, OccurrenceStatus.aktif.name],
      );

      Future<void> record(ImportCandidate c, String eventId) =>
          txn.insert('import_records', {
            'batch_id': batchId,
            'source_key': c.sourceKey,
            'location': c.sourceLocation,
            'event_id': eventId,
            'spec': jsonEncode(SpecJson.encode(c.spec)),
          }, conflictAlgorithm: ConflictAlgorithm.replace);

      for (final c in plan.candidates) {
        final old = records[c.sourceKey];
        if (old != null) {
          // Sudah pernah diimpor: hanya diganti pada mode "ganti".
          if (!replace || c.status == CandidateStatus.sama) continue;
          await cancelEvent(old['event_id']! as String);
        }
        final first = await _create(txn, c.spec, batchId: batchId);
        await record(c, first.eventId);
      }
      if (replace) {
        for (final key in plan.removedSourceKeys) {
          final old = records[key];
          if (old != null) await cancelEvent(old['event_id']! as String);
        }
      }

      final span = await txn.rawQuery(
        'SELECT MIN(start_local) AS a, MAX(start_local) AS b, '
        'COUNT(DISTINCT event_id) AS n FROM occurrences '
        'WHERE batch_id = ? AND status != ?',
        [batchId, OccurrenceStatus.dibatalkan.name],
      );
      final a = span.first['a'] as String?;
      final bKey = span.first['b'] as String?;
      final count = (span.first['n'] as int?) ?? 0;
      final starts = plan.candidates.map((c) => c.spec.start).toList()..sort();
      final rangeStart = a != null
          ? dateOnly(parseLocalKey(a))
          : dateOnly(starts.isEmpty ? now : starts.first);
      final rangeEnd = bKey != null
          ? dateOnly(parseLocalKey(bKey))
          : dateOnly(starts.isEmpty ? now : starts.last);
      final b = existing == null
          ? ImportBatch(
              id: batchId,
              name: plan.batchName,
              sourceName: plan.sourceName,
              format: plan.format,
              importedAt: now,
              rangeStart: rangeStart,
              rangeEnd: rangeEnd,
              count: count,
              fileHash: plan.fileHash,
              sourceDetail: plan.sourceDetail,
            )
          : existing.copyWith(
              importedAt: now,
              rangeStart: rangeStart,
              rangeEnd: rangeEnd,
              count: count,
              fileHash: plan.fileHash,
            );
      await txn.insert(
        'import_batches',
        _batchRow(b),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return b;
    });
    notifyListeners();
    return batch;
  }

  @override
  Future<ImportBatch?> batchByHash(String fileHash) async {
    final rows = await _db.query(
      'import_batches',
      where: 'file_hash = ? AND status = ?',
      whereArgs: [fileHash, BatchStatus.aktif.name],
      orderBy: 'imported_at DESC',
      limit: 1,
    );
    return rows.isEmpty ? null : _batchFrom(rows.first);
  }

  @override
  Future<List<ImportRecord>> importRecords(String batchId) async {
    final rows = await _db.rawQuery(
      'SELECT r.*, e.revision AS revision, '
      '(SELECT COUNT(*) FROM occurrences o WHERE o.event_id = r.event_id '
      ' AND o.is_exception = 1) AS exceptions, '
      '(SELECT COUNT(*) FROM occurrences o WHERE o.event_id = r.event_id '
      ' AND o.status != ?) AS alive '
      'FROM import_records r LEFT JOIN events e ON e.id = r.event_id '
      'WHERE r.batch_id = ?',
      [OccurrenceStatus.dibatalkan.name, batchId],
    );
    return [
      for (final r in rows)
        ImportRecord(
          batchId: batchId,
          sourceKey: r['source_key']! as String,
          location: r['location']! as String,
          eventId: r['event_id']! as String,
          spec: SpecJson.decode(
            (jsonDecode(r['spec']! as String) as Map).cast<String, Object?>(),
          ),
          editedLocally:
              ((r['revision'] as int?) ?? 1) > 1 ||
              ((r['exceptions'] as int?) ?? 0) > 0,
          active: ((r['alive'] as int?) ?? 0) > 0,
        ),
    ];
  }

  @override
  Future<int> cancelImportBatch(String batchId) async {
    final cancelled = await _db.transaction((txn) async {
      final rows = await txn.query(
        'import_batches',
        where: 'id = ?',
        whereArgs: [batchId],
      );
      if (rows.isEmpty) throw StateError('Kelompok impor tidak ditemukan.');
      final n = await txn.update(
        'occurrences',
        {'status': OccurrenceStatus.dibatalkan.name, 'updated_at': _nowKey},
        where: 'batch_id = ? AND status = ?',
        whereArgs: [batchId, OccurrenceStatus.aktif.name],
      );
      await txn.update(
        'import_batches',
        {'status': BatchStatus.dibatalkan.name},
        where: 'id = ?',
        whereArgs: [batchId],
      );
      return n;
    });
    notifyListeners();
    return cancelled;
  }

  // ------------------------------------------------------------ kategori

  @override
  Future<List<CategoryInfo>> categories() async {
    final rows = await _db.query('categories', orderBy: 'sort ASC, label ASC');
    return [for (final r in rows) AgendaDatabase.categoryFrom(r)];
  }

  @override
  Future<void> saveCategory(CategoryInfo info) async {
    await _db.insert(
      'categories',
      AgendaDatabase.categoryRow(info),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    notifyListeners();
  }

  @override
  Future<void> reorderCategories(List<String> ids) async {
    await _db.transaction((txn) async {
      for (var i = 0; i < ids.length; i++) {
        await txn.update(
          'categories',
          {'sort': i},
          where: 'id = ?',
          whereArgs: [ids[i]],
        );
      }
    });
    notifyListeners();
  }

  @override
  Future<int> countInCategory(String id) async =>
      Sqflite.firstIntValue(
        await _db.rawQuery('SELECT COUNT(*) FROM events WHERE category = ?', [
          id,
        ]),
      ) ??
      0;

  @override
  Future<int> deleteCategory(String id, {required Category moveTo}) async {
    if (moveTo.id == id) {
      throw ArgumentError('Kategori tujuan harus berbeda.');
    }
    final moved = await _db.transaction((txn) async {
      final n = await txn.update(
        'events',
        {'category': moveTo.id, 'updated_at': _nowKey},
        where: 'category = ?',
        whereArgs: [id],
      );
      await txn.update(
        'occurrences',
        {'category': moveTo.id, 'updated_at': _nowKey},
        where: 'category = ?',
        whereArgs: [id],
      );
      await txn.delete('categories', where: 'id = ?', whereArgs: [id]);
      return n;
    });
    notifyListeners();
    return moved;
  }

  // ----------------------------------------------------- data mentah

  /// Untuk tes dan alat pengembang: menandai selesai dengan waktu tertentu.
  Future<void> markDoneAt(String occurrenceId, DateTime at) async {
    await _db.update(
      'occurrences',
      {
        'status': OccurrenceStatus.selesai.name,
        'completed_at': localKey(at),
        'updated_at': _nowKey,
      },
      where: 'id = ? AND status = ?',
      whereArgs: [occurrenceId, OccurrenceStatus.aktif.name],
    );
    notifyListeners();
  }
}
