import 'package:flutter/foundation.dart' show ChangeNotifier;

import '../domain/agenda_repository.dart';
import '../domain/category_catalog.dart';
import '../domain/clock.dart';
import '../domain/import_models.dart';
import '../domain/models.dart';
import '../domain/recurrence.dart';

/// Repository DATA CONTOH di memori untuk Tahap A.
///
/// Semua perubahan hilang saat aplikasi ditutup. Tidak ada alarm/notifikasi
/// yang didaftarkan. Diganti SQLite pada Tahap B.
class SampleAgendaRepository extends ChangeNotifier
    implements AgendaRepository {
  SampleAgendaRepository(this._clock, {bool seed = true}) {
    if (seed) _seed();
  }

  final Clock _clock;
  final Map<String, Event> _events = {};
  final Map<String, Occurrence> _occurrences = {};
  final Map<String, ImportBatch> _batches = {};
  final List<CategoryInfo> _categories = [...defaultCategories];
  int _nextId = 1;

  /// Horizon materialisasi kemunculan berulang (data contoh saja).
  static const int horizonDays = 366;

  @override
  bool get isSampleData => true;

  @override
  void reload() => notifyListeners();

  /// Data contoh sudah dimaterialisasi 366 hari saat dibuat.
  @override
  Future<void> extendHorizon() async {}

  String _id(String prefix) => '$prefix${_nextId++}';

  DateTime get _horizon {
    final now = _clock.now();
    return DateTime(now.year, now.month, now.day + horizonDays);
  }

  // ---------------------------------------------------------------- query

  @override
  Future<List<Occurrence>> occurrencesBetween(
    DateTime from,
    DateTime to,
  ) async {
    final list =
        _occurrences.values
            .where((o) => !o.start.isBefore(from) && o.start.isBefore(to))
            .where((o) => o.status != OccurrenceStatus.dibatalkan)
            .toList()
          ..sort((a, b) {
            if (a.allDay != b.allDay) return a.allDay ? -1 : 1;
            return a.start.compareTo(b.start);
          });
    return list;
  }

  @override
  Future<Occurrence?> occurrence(String id) async {
    final o = _occurrences[id];
    if (o == null || o.status == OccurrenceStatus.dibatalkan) return null;
    return o;
  }

  @override
  Future<Event?> event(String id) async => _events[id];

  // ---------------------------------------------------------------- write

  @override
  Future<Occurrence> createEvent(EventSpec spec, {String? batchId}) async {
    final first = _createSilently(spec, batchId: batchId);
    notifyListeners();
    return first;
  }

  Occurrence _createSilently(EventSpec spec, {String? batchId}) {
    final validation = validateSpec(spec);
    if (!validation.isValid) {
      throw ArgumentError(validation.errors.values.first);
    }
    final event = Event(
      id: _id('e'),
      spec: spec.copyWith(title: spec.title.trim()),
      batchId: batchId,
    );
    _events[event.id] = event;
    final created = _materialize(event);
    return created.isNotEmpty
        ? created.first
        : _addOccurrence(event, event.spec.start);
  }

  List<Occurrence> _materialize(Event event, {DateTime? from}) {
    final spec = event.spec;
    final starts = expandStarts(spec.start, spec.repeat, horizon: _horizon);
    final duration = spec.end?.difference(spec.start);
    final result = <Occurrence>[];
    for (final s in starts) {
      if (from != null && s.isBefore(from)) continue;
      final id = '${event.id}@${s.toIso8601String()}';
      if (_occurrences.containsKey(id)) continue;
      result.add(_addOccurrence(event, s, duration: duration));
    }
    return result;
  }

  Occurrence _addOccurrence(Event event, DateTime start, {Duration? duration}) {
    final o = Occurrence(
      id: '${event.id}@${start.toIso8601String()}',
      eventId: event.id,
      originalStart: start,
      details: event.spec.copyWith(
        start: start,
        end: duration == null ? null : start.add(duration),
        clearEnd: duration == null,
      ),
      batchId: event.batchId,
    );
    _occurrences[o.id] = o;
    return o;
  }

  Occurrence _require(String id) {
    final o = _occurrences[id];
    if (o == null) throw StateError('Kegiatan tidak ditemukan.');
    return o;
  }

  @override
  Future<void> updateEvent(
    String occurrenceId,
    EventSpec spec,
    EditScope scope,
  ) async {
    final validation = validateSpec(spec);
    if (!validation.isValid) {
      throw ArgumentError(validation.errors.values.first);
    }
    final target = _require(occurrenceId);
    final event = _events[target.eventId]!;
    if (!event.spec.repeat.isRepeating) {
      // Kegiatan tunggal: perbarui event lalu bangun ulang kemunculannya.
      final updated = event.copyWith(spec: spec, revision: event.revision + 1);
      _events[event.id] = updated;
      _occurrences.remove(occurrenceId);
      final created = _materialize(updated);
      if (target.isDone && created.isNotEmpty) {
        _occurrences[created.first.id] = created.first.copyWith(
          status: OccurrenceStatus.selesai,
          completedAt: target.completedAt,
        );
      }
      notifyListeners();
      return;
    }
    if (scope == EditScope.thisOccurrence) {
      // Pengecualian satu kemunculan; rangkaian lain tidak berubah.
      _occurrences[occurrenceId] = target.copyWith(
        details: spec.copyWith(repeat: target.details.repeat),
        isException: true,
        clearSnooze: true,
      );
      notifyListeners();
      return;
    }
    // Seluruh rangkaian: hanya kemunculan yang belum selesai diganti.
    // Riwayat selesai dipertahankan (PRD §9).
    final updated = event.copyWith(spec: spec, revision: event.revision + 1);
    _events[event.id] = updated;
    _occurrences.removeWhere(
      (_, o) =>
          o.eventId == event.id &&
          !o.isDone &&
          !o.originalStart.isBefore(target.originalStart),
    );
    _materialize(updated, from: spec.start);
    notifyListeners();
  }

  @override
  Future<int> deleteEvent(String occurrenceId, EditScope scope) async {
    final target = _require(occurrenceId);
    var removed = 0;
    if (scope == EditScope.thisOccurrence) {
      _occurrences[occurrenceId] = target.copyWith(
        status: OccurrenceStatus.dibatalkan,
      );
      removed = 1;
    } else {
      for (final o in _occurrences.values.toList()) {
        if (o.eventId == target.eventId &&
            !o.isDone &&
            !o.originalStart.isBefore(target.originalStart) &&
            o.status != OccurrenceStatus.dibatalkan) {
          _occurrences[o.id] = o.copyWith(status: OccurrenceStatus.dibatalkan);
          removed++;
        }
      }
    }
    notifyListeners();
    return removed;
  }

  @override
  Future<void> markDone(String occurrenceId) async {
    final o = _require(occurrenceId);
    if (!o.isActive) return; // idempoten: cegah double tap
    _occurrences[occurrenceId] = o.copyWith(
      status: OccurrenceStatus.selesai,
      completedAt: _clock.now(),
      clearSnooze: true,
    );
    notifyListeners();
  }

  @override
  Future<void> undoDone(String occurrenceId) async {
    final o = _require(occurrenceId);
    if (!o.isDone) return;
    _occurrences[occurrenceId] = o.copyWith(
      status: OccurrenceStatus.aktif,
      clearCompletedAt: true,
    );
    notifyListeners();
  }

  @override
  Future<void> snooze(String occurrenceId, DateTime until) async {
    final o = _require(occurrenceId);
    if (!o.isActive) {
      throw StateError('Hanya kegiatan aktif yang bisa ditunda.');
    }
    _occurrences[occurrenceId] = o.copyWith(snoozedUntil: until);
    notifyListeners();
  }

  // ---------------------------------------------------------------- impor

  @override
  Future<List<ImportBatch>> importBatches() async =>
      _batches.values.toList()
        ..sort((a, b) => b.importedAt.compareTo(a.importedAt));

  @override
  Future<ImportBatch?> importBatch(String batchId) async => _batches[batchId];

  @override
  Future<List<Occurrence>> batchOccurrences(String batchId) async =>
      _occurrences.values.where((o) => o.batchId == batchId).toList()
        ..sort((a, b) => a.start.compareTo(b.start));

  /// Catatan sumber per kelompok: kunci sumber → (event, isi saat impor).
  final Map<String, Map<String, ({String eventId, ImportCandidate source})>>
  _records = {};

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
    final existing = plan.isUpdate ? _batches[plan.updateBatchId] : null;
    if (plan.isUpdate && existing == null) {
      throw StateError('Kelompok impor tidak ditemukan.');
    }
    final batchId = existing?.id ?? _id('b');
    final records = _records.putIfAbsent(batchId, () => {});
    final replace =
        plan.isUpdate && plan.updateMode == BatchUpdateMode.replaceUnfinished;

    void cancelEvent(String eventId) {
      for (final o in _occurrences.values.toList()) {
        if (o.eventId == eventId && o.isActive) {
          _occurrences[o.id] = o.copyWith(status: OccurrenceStatus.dibatalkan);
        }
      }
    }

    for (final c in plan.candidates) {
      final old = records[c.sourceKey];
      if (old != null) {
        if (!replace || c.status == CandidateStatus.sama) continue;
        cancelEvent(old.eventId);
      }
      final first = _createSilently(c.spec, batchId: batchId);
      records[c.sourceKey] = (eventId: first.eventId, source: c);
    }
    if (replace) {
      for (final key in plan.removedSourceKeys) {
        final old = records[key];
        if (old != null) cancelEvent(old.eventId);
      }
    }
    final alive =
        _occurrences.values
            .where(
              (o) =>
                  o.batchId == batchId &&
                  o.status != OccurrenceStatus.dibatalkan,
            )
            .toList()
          ..sort((a, b) => a.start.compareTo(b.start));
    final now = _clock.now();
    final eventCount = {for (final o in alive) o.eventId}.length;
    final rangeStart = dateOnly(alive.isEmpty ? now : alive.first.start);
    final rangeEnd = dateOnly(alive.isEmpty ? now : alive.last.start);
    final batch = existing == null
        ? ImportBatch(
            id: batchId,
            name: plan.batchName,
            sourceName: plan.sourceName,
            format: plan.format,
            importedAt: now,
            rangeStart: rangeStart,
            rangeEnd: rangeEnd,
            count: eventCount,
            fileHash: plan.fileHash,
            sourceDetail: plan.sourceDetail,
          )
        : existing.copyWith(
            importedAt: now,
            rangeStart: rangeStart,
            rangeEnd: rangeEnd,
            count: eventCount,
            fileHash: plan.fileHash,
          );
    _batches[batchId] = batch;
    notifyListeners();
    return batch;
  }

  @override
  Future<ImportBatch?> batchByHash(String fileHash) async {
    for (final b in _batches.values) {
      if (b.fileHash == fileHash && b.status == BatchStatus.aktif) return b;
    }
    return null;
  }

  @override
  Future<List<ImportRecord>> importRecords(String batchId) async {
    final records = _records[batchId] ?? const {};
    return [
      for (final e in records.entries)
        ImportRecord(
          batchId: batchId,
          sourceKey: e.key,
          location: e.value.source.sourceLocation,
          eventId: e.value.eventId,
          spec: e.value.source.spec,
          editedLocally:
              (_events[e.value.eventId]?.revision ?? 1) > 1 ||
              _occurrences.values.any(
                (o) => o.eventId == e.value.eventId && o.isException,
              ),
          active: _occurrences.values.any(
            (o) =>
                o.eventId == e.value.eventId &&
                o.status != OccurrenceStatus.dibatalkan,
          ),
        ),
    ];
  }

  @override
  Future<int> cancelImportBatch(String batchId) async {
    final batch = _batches[batchId];
    if (batch == null) throw StateError('Kelompok impor tidak ditemukan.');
    var cancelled = 0;
    for (final o in _occurrences.values.toList()) {
      if (o.batchId == batchId && o.isActive) {
        _occurrences[o.id] = o.copyWith(status: OccurrenceStatus.dibatalkan);
        cancelled++;
      }
    }
    _batches[batchId] = batch.copyWith(status: BatchStatus.dibatalkan);
    notifyListeners();
    return cancelled;
  }

  // ------------------------------------------------------------ kategori

  @override
  Future<List<CategoryInfo>> categories() async =>
      [..._categories]..sort((a, b) => a.sort.compareTo(b.sort));

  @override
  Future<void> saveCategory(CategoryInfo info) async {
    final i = _categories.indexWhere((c) => c.id == info.id);
    if (i < 0) {
      _categories.add(info);
    } else {
      _categories[i] = info;
    }
    notifyListeners();
  }

  @override
  Future<void> reorderCategories(List<String> ids) async {
    for (var i = 0; i < ids.length; i++) {
      final j = _categories.indexWhere((c) => c.id == ids[i]);
      if (j >= 0) _categories[j] = _categories[j].copyWith(sort: i);
    }
    notifyListeners();
  }

  @override
  Future<int> countInCategory(String id) async =>
      _events.values.where((e) => e.spec.category.id == id).length;

  @override
  Future<int> deleteCategory(String id, {required Category moveTo}) async {
    if (moveTo.id == id) {
      throw ArgumentError('Kategori tujuan harus berbeda.');
    }
    var moved = 0;
    for (final e in _events.values.toList()) {
      if (e.spec.category.id != id) continue;
      _events[e.id] = e.copyWith(spec: e.spec.copyWith(category: moveTo));
      moved++;
    }
    for (final o in _occurrences.values.toList()) {
      if (o.category.id != id) continue;
      _occurrences[o.id] = o.copyWith(
        details: o.details.copyWith(category: moveTo),
      );
    }
    _categories.removeWhere((c) => c.id == id);
    notifyListeners();
    return moved;
  }

  // ---------------------------------------------------------------- seed

  void _seed() {
    final now = _clock.now();
    final zone = _clock.zoneLabel;
    DateTime day(int offset, [int h = 0, int m = 0]) =>
        DateTime(now.year, now.month, now.day + offset, h, m);

    Occurrence add(
      String title,
      Category category,
      DateTime start, {
      DateTime? end,
      bool allDay = false,
      String note = '',
      RepeatRule repeat = RepeatRule.none,
      ReminderOption reminder = ReminderOption.atStart,
      String? batchId,
    }) {
      return _createSilently(
        EventSpec(
          title: title,
          category: category,
          start: start,
          end: end,
          allDay: allDay,
          note: note,
          repeat: repeat,
          reminder: reminder,
          zoneLabel: zone,
        ),
        batchId: batchId,
      );
    }

    final olahraga = add('Olahraga pagi', Category.pribadi, day(0, 6));
    _occurrences[olahraga.id] = olahraga.copyWith(
      status: OccurrenceStatus.selesai,
      completedAt: day(0, 6, 40),
    );
    add(
      'Inspeksi SP 21',
      Category.pekerjaan,
      day(0, 8),
      end: day(0, 10),
      note: 'Bawa checklist APD dan formulir temuan.',
    );
    add(
      'Belajar basis data',
      Category.kuliah,
      day(0, 19),
      end: day(0, 20, 30),
      reminder: ReminderOption.before10m,
    );
    add('Siapkan perlengkapan', Category.pribadi, day(0, 21));
    add('Bayar listrik', Category.pribadi, day(-1, 17));
    add('Shift pagi', Category.pekerjaan, day(1, 7), end: day(1, 15));
    add(
      'Rapat evaluasi K3',
      Category.pekerjaan,
      day(5, 9),
      end: day(5, 10, 30),
      reminder: ReminderOption.before30m,
    );
    final tugas = add('Kumpul tugas RPL', Category.kuliah, day(-6, 23));
    _occurrences[tugas.id] = tugas.copyWith(
      status: OccurrenceStatus.selesai,
      completedAt: day(-6, 22),
    );
    add(
      'Cuti',
      Category.pribadi,
      day(12),
      allDay: true,
      reminder: ReminderOption.none,
    );
    add(
      'Olahraga sore',
      Category.pribadi,
      day(2, 16, 30),
      repeat: const RepeatRule(
        frequency: RepeatFrequency.weekly,
        weekdays: {DateTime.tuesday, DateTime.saturday},
      ),
    );

    // Satu kelompok impor contoh (ICS kuliah).
    const batchId = 'b-contoh';
    final kuliahStart = day(2, 10);
    add(
      'Kuliah Basis Data',
      Category.kuliah,
      kuliahStart,
      end: kuliahStart.add(const Duration(minutes: 100)),
      repeat: RepeatRule(
        frequency: RepeatFrequency.weekly,
        until: day(2 + 7 * 7),
      ),
      reminder: ReminderOption.before30m,
      batchId: batchId,
    );
    final batchItems = _occurrences.values
        .where((o) => o.batchId == batchId)
        .toList();
    _batches[batchId] = ImportBatch(
      id: batchId,
      name: 'Jadwal kuliah semester ganjil',
      sourceName: 'jadwal_kuliah.ics',
      format: ImportFormat.ics,
      importedAt: day(-10, 20),
      rangeStart: dateOnly(kuliahStart),
      rangeEnd: dateOnly(day(2 + 7 * 7)),
      count: batchItems.length,
    );
  }
}

/// Menyalin data contoh ke [target] (dipakai menu Alat pengembang).
/// Mengembalikan jumlah kegiatan yang dibuat.
Future<int> seedSampleData(AgendaRepository target, Clock clock) async {
  final sample = SampleAgendaRepository(clock);
  final now = clock.now();
  final all = await sample.occurrencesBetween(
    DateTime(now.year, now.month, now.day - 30),
    DateTime(now.year, now.month, now.day + 400),
  );
  final created = <String, Occurrence>{};
  for (final o in all) {
    if (created.containsKey(o.eventId)) continue;
    final event = await sample.event(o.eventId);
    if (event == null) continue;
    created[o.eventId] = await target.createEvent(event.spec);
  }
  for (final o in all.where((o) => o.isDone)) {
    final first = created[o.eventId];
    if (first != null && first.start == o.start) {
      await target.markDone(first.id);
    }
  }
  return created.length;
}
