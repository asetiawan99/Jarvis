import 'category_catalog.dart';
import 'clock.dart';

/// Kategori kegiatan. Hanya identitas stabil ([id]) yang disimpan di
/// database; nama, warna, ikon, kata kunci, dan jenis pengingat bawaan
/// diatur pengguna di Pengaturan → Kategori lewat [CategoryCatalog]
/// (keputusan pengguna 30 Nov 2026). Warna di UI selalu disertai nama/ikon
/// (PRD §5).
class Category {
  const Category(this.id);

  final String id;

  /// Identitas yang disimpan (nama lama saat kategori masih enum).
  String get name => id;

  /// Nama tampil dari katalog saat ini.
  String get label => CategoryCatalog.current.infoOf(this).label;

  /// Kategori yang tersedia, sesuai urutan di Pengaturan.
  static List<Category> get values => CategoryCatalog.current.categories;

  static Category byId(String id) => Category(id);

  static const pribadi = Category('pribadi');
  static const kuliah = Category('kuliah');
  static const pekerjaan = Category('pekerjaan');
  static const rapatEvent = Category('rapat_event');

  /// "Agenda Yayasan" (ID lama dipertahankan).
  static const agendaYayasan = Category('agenda_yayan');
  static const rapatKoordinasi = Category('rapat_koordinasi');
  static const rapatTuTps = Category('rapat_tu_tps');
  static const organisasi = Category('organisasi');
  static const bank = Category('bank');

  @override
  bool operator ==(Object other) => other is Category && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'Category($id)';
}

/// Cara pengingat berbunyi (keputusan pengguna 30 Nov 2026): notifikasi
/// biasa, atau alarm layar penuh yang berbunyi walau HP senyap.
enum AlertType {
  notification('Notifikasi'),
  alarm('Alarm');

  const AlertType(this.label);
  final String label;
}

/// Status occurrence (PRD §9). Lewat jam tidak otomatis berarti selesai.
enum OccurrenceStatus {
  aktif('Aktif'),
  selesai('Selesai'),
  dibatalkan('Dibatalkan');

  const OccurrenceStatus(this.label);
  final String label;
}

enum RepeatFrequency {
  none('Tidak berulang'),
  daily('Harian'),
  weekly('Mingguan'),
  monthly('Bulanan'),
  yearly('Tahunan');

  const RepeatFrequency(this.label);
  final String label;
}

const List<String> weekdayShortNames = [
  'Sen',
  'Sel',
  'Rab',
  'Kam',
  'Jum',
  'Sab',
  'Min',
];

class RepeatRule {
  const RepeatRule({
    this.frequency = RepeatFrequency.none,
    this.interval = 1,
    this.weekdays = const {},
    this.until,
  }) : assert(interval > 0);

  static const RepeatRule none = RepeatRule();

  final RepeatFrequency frequency;

  /// Interval positif, misalnya setiap 2 minggu.
  final int interval;

  /// Hari untuk pengulangan mingguan, `DateTime.monday`..`DateTime.sunday`.
  final Set<int> weekdays;

  /// Tanggal akhir opsional (inklusif).
  final DateTime? until;

  bool get isRepeating => frequency != RepeatFrequency.none;

  RepeatRule copyWith({
    RepeatFrequency? frequency,
    int? interval,
    Set<int>? weekdays,
    DateTime? until,
    bool clearUntil = false,
  }) {
    return RepeatRule(
      frequency: frequency ?? this.frequency,
      interval: interval ?? this.interval,
      weekdays: weekdays ?? this.weekdays,
      until: clearUntil ? null : (until ?? this.until),
    );
  }

  /// Ringkasan bahasa Indonesia untuk detail dan kartu draf.
  String describe(DateTime start) {
    final every = interval == 1 ? 'Setiap' : 'Setiap $interval';
    switch (frequency) {
      case RepeatFrequency.none:
        return 'Tidak berulang';
      case RepeatFrequency.daily:
        return interval == 1 ? 'Setiap hari' : '$every hari';
      case RepeatFrequency.weekly:
        final days = (weekdays.isEmpty ? {start.weekday} : weekdays).toList()
          ..sort();
        final names = days.map((d) => weekdayShortNames[d - 1]).join(', ');
        return interval == 1
            ? 'Setiap minggu: $names'
            : '$every minggu: $names';
      case RepeatFrequency.monthly:
        return '$every bulan, tanggal ${start.day}';
      case RepeatFrequency.yearly:
        return interval == 1 ? 'Setiap tahun' : '$every tahun';
    }
  }

  @override
  bool operator ==(Object other) =>
      other is RepeatRule &&
      other.frequency == frequency &&
      other.interval == interval &&
      other.until == until &&
      other.weekdays.length == weekdays.length &&
      other.weekdays.containsAll(weekdays);

  @override
  int get hashCode => Object.hash(
    frequency,
    interval,
    until,
    Object.hashAllUnordered(weekdays),
  );
}

/// Pilihan pengingat (PRD §10). Default: saat kegiatan.
enum ReminderOption {
  none('Tanpa pengingat', null),
  atStart('Saat kegiatan', Duration.zero),
  before10m('10 menit sebelum', Duration(minutes: 10)),
  before30m('30 menit sebelum', Duration(minutes: 30)),
  before1h('1 jam sebelum', Duration(hours: 1)),
  before1d('1 hari sebelum', Duration(days: 1));

  const ReminderOption(this.label, this.offset);
  final String label;
  final Duration? offset;
}

/// Isi kegiatan yang diedit pengguna atau dihasilkan chat/impor.
class EventSpec {
  const EventSpec({
    required this.title,
    required this.start,
    this.category = Category.pribadi,
    this.note = '',
    this.end,
    this.allDay = false,
    this.repeat = RepeatRule.none,
    this.reminder = ReminderOption.atStart,
    this.zoneLabel = '',
    this.alert = AlertType.notification,
  });

  final String title;
  final Category category;
  final String note;

  /// Waktu lokal mulai. Untuk all-day hanya tanggalnya yang berarti.
  final DateTime start;
  final DateTime? end;
  final bool allDay;
  final RepeatRule repeat;
  final ReminderOption reminder;
  final String zoneLabel;

  /// Notifikasi atau alarm saat pengingat tiba.
  final AlertType alert;

  EventSpec copyWith({
    String? title,
    Category? category,
    String? note,
    DateTime? start,
    DateTime? end,
    bool clearEnd = false,
    bool? allDay,
    RepeatRule? repeat,
    ReminderOption? reminder,
    String? zoneLabel,
    AlertType? alert,
  }) {
    return EventSpec(
      title: title ?? this.title,
      category: category ?? this.category,
      note: note ?? this.note,
      start: start ?? this.start,
      end: clearEnd ? null : (end ?? this.end),
      allDay: allDay ?? this.allDay,
      repeat: repeat ?? this.repeat,
      reminder: reminder ?? this.reminder,
      zoneLabel: zoneLabel ?? this.zoneLabel,
      alert: alert ?? this.alert,
    );
  }
}

/// Hasil validasi formulir/draf (PRD §8).
class SpecValidation {
  const SpecValidation(this.errors);

  final Map<String, String> errors;

  bool get isValid => errors.isEmpty;
}

SpecValidation validateSpec(EventSpec spec) {
  final errors = <String, String>{};
  if (spec.title.trim().isEmpty) {
    errors['title'] = 'Judul wajib diisi.';
  }
  final end = spec.end;
  if (!spec.allDay && end != null && !end.isAfter(spec.start)) {
    errors['end'] = 'Waktu akhir harus sesudah waktu mulai.';
  }
  if (spec.repeat.interval < 1) {
    errors['repeat'] = 'Interval pengulangan harus positif.';
  }
  final until = spec.repeat.until;
  if (spec.repeat.isRepeating &&
      until != null &&
      dateOnly(until).isBefore(dateOnly(spec.start))) {
    errors['repeat'] = 'Tanggal akhir pengulangan harus sesudah tanggal mulai.';
  }
  return SpecValidation(errors);
}

class Event {
  const Event({
    required this.id,
    required this.spec,
    this.revision = 1,
    this.batchId,
  });

  final String id;
  final EventSpec spec;
  final int revision;
  final String? batchId;

  Event copyWith({EventSpec? spec, int? revision, String? batchId}) => Event(
    id: id,
    spec: spec ?? this.spec,
    revision: revision ?? this.revision,
    batchId: batchId ?? this.batchId,
  );
}

/// Satu kemunculan kegiatan (PRD §8). [details] adalah isi efektif,
/// bisa berbeda dari rangkaian jika diedit "Kemunculan ini".
class Occurrence {
  const Occurrence({
    required this.id,
    required this.eventId,
    required this.originalStart,
    required this.details,
    this.status = OccurrenceStatus.aktif,
    this.completedAt,
    this.snoozedUntil,
    this.batchId,
    this.isException = false,
  });

  final String id;
  final String eventId;
  final DateTime originalStart;
  final EventSpec details;
  final OccurrenceStatus status;
  final DateTime? completedAt;

  /// Waktu pengingat baru setelah ditunda. Jadwal kegiatan tidak bergeser.
  final DateTime? snoozedUntil;
  final String? batchId;
  final bool isException;

  String get title => details.title;
  Category get category => details.category;
  DateTime get start => details.start;
  DateTime? get end => details.end;
  bool get allDay => details.allDay;
  bool get isActive => status == OccurrenceStatus.aktif;
  bool get isDone => status == OccurrenceStatus.selesai;
  bool get isRecurring => details.repeat.isRepeating;

  /// Waktu pemicu pengingat efektif; null bila tanpa pengingat.
  DateTime? get reminderAt {
    if (snoozedUntil != null) return snoozedUntil;
    final offset = details.reminder.offset;
    if (offset == null) return null;
    return start.subtract(offset);
  }

  /// Aktif dan waktunya sudah lewat: tampil di bagian "Terlewat".
  bool isOverdue(DateTime now) {
    if (!isActive) return false;
    if (allDay) return dateOnly(start).isBefore(dateOnly(now));
    return (end ?? start).isBefore(now);
  }

  Occurrence copyWith({
    EventSpec? details,
    OccurrenceStatus? status,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    DateTime? snoozedUntil,
    bool clearSnooze = false,
    bool? isException,
  }) {
    return Occurrence(
      id: id,
      eventId: eventId,
      originalStart: originalStart,
      details: details ?? this.details,
      status: status ?? this.status,
      completedAt: clearCompletedAt ? null : (completedAt ?? this.completedAt),
      snoozedUntil: clearSnooze ? null : (snoozedUntil ?? this.snoozedUntil),
      batchId: batchId,
      isException: isException ?? this.isException,
    );
  }
}

enum EditScope {
  thisOccurrence('Kemunculan ini'),
  wholeSeries('Seluruh rangkaian');

  const EditScope(this.label);
  final String label;
}

/// Ringkasan satu hari (PRD §7): total kegiatan dan yang selesai.
class DaySummary {
  const DaySummary({required this.total, required this.done});

  final int total;
  final int done;
}

DaySummary summarize(Iterable<Occurrence> items) {
  final list = items
      .where((o) => o.status != OccurrenceStatus.dibatalkan)
      .toList();
  return DaySummary(
    total: list.length,
    done: list.where((o) => o.isDone).length,
  );
}

/// Occurrence aktif paling dekat setelah [now] (PRD §7 "Berikutnya").
Occurrence? nextUpcoming(Iterable<Occurrence> items, DateTime now) {
  final candidates =
      items
          .where((o) => o.isActive && !o.allDay && !o.start.isBefore(now))
          .toList()
        ..sort((a, b) => a.start.compareTo(b.start));
  return candidates.isEmpty ? null : candidates.first;
}

/// Kegiatan yang bentrok: interval tumpang tindih; tanpa akhir hanya
/// dibandingkan sebagai waktu mulai bersamaan (PRD §9).
bool overlaps(EventSpec a, EventSpec b) {
  if (a.allDay || b.allDay) return false;
  final aEnd = a.end;
  final bEnd = b.end;
  if (aEnd == null || bEnd == null) {
    if (aEnd == null && bEnd == null) return a.start == b.start;
    final ranged = aEnd == null ? b : a;
    final point = aEnd == null ? a : b;
    return !point.start.isBefore(ranged.start) &&
        point.start.isBefore(ranged.end!);
  }
  return a.start.isBefore(bEnd) && b.start.isBefore(aEnd);
}
