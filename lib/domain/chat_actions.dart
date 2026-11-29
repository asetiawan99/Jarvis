import 'chat_interpreter.dart';
import 'clock.dart';
import 'models.dart';
import 'roster.dart';

/// Tindakan chat atas kegiatan yang SUDAH ada (PRD §11): ubah jadwal,
/// batalkan, tandai selesai, tunda. Pengenalan di sini deterministik;
/// eksekusinya selalu lewat kartu tindakan yang dikonfirmasi pengguna.
enum ActionKind {
  edit('Ubah jadwal'),
  delete('Batalkan kegiatan'),
  done('Tandai selesai'),
  snooze('Tunda pengingat');

  const ActionKind(this.label);
  final String label;
}

class ActionRequest {
  const ActionRequest({
    required this.kind,
    this.query = '',
    this.refersBack = false,
    this.targetDate,
    this.newDate,
    this.newHour,
    this.newMinute = 0,
    this.newPeriod,
    this.snooze,
    this.newExact24 = false,
  });

  final ActionKind kind;

  /// Kata-kata judul kegiatan yang dimaksud (boleh kosong).
  final String query;

  /// "yang tadi", "itu": pakai kegiatan yang terakhir dibicarakan.
  final bool refersBack;

  /// Tanggal yang menunjuk kegiatan ("rapat besok").
  final DateTime? targetDate;

  /// Ubah: tanggal dan/atau jam baru ("jadi jam 10 pagi", "ke lusa").
  final DateTime? newDate;
  final int? newHour;
  final int newMinute;
  final DayPeriod? newPeriod;

  /// Tunda: lama penundaan (bawaan 10 menit).
  final Duration? snooze;

  /// Jam baru ditulis "09.00"/"14.30": format 24 jam.
  final bool newExact24;

  bool get hasNewTime => newHour != null;
  int? get resolvedNewHour => newExact24 && newPeriod == null
      ? newHour
      : resolveHour(newHour, newPeriod);
  bool get newHourAmbiguous => newHour != null && resolvedNewHour == null;

  ActionRequest withTime(int hour, int minute, DayPeriod? period) =>
      ActionRequest(
        kind: kind,
        query: query,
        refersBack: refersBack,
        targetDate: targetDate,
        newDate: newDate,
        newHour: hour,
        newMinute: minute,
        newPeriod: period,
        snooze: snooze,
      );
}

final _done = RegExp(
  r'^(tolong\s+)?(tandai|tandain)?\s*(sudah\s+|udah\s+)?selesai\b'
  r'|\b(tandai|tandain)\b.*\bselesai\b'
  r'|\b(sudah|udah)\s+(selesai|beres|kelar)\b',
  caseSensitive: false,
);
final _doneWords = RegExp(
  r'(tandai|tandain|sudah|udah|selesai|beres|kelar)',
  caseSensitive: false,
);
final _snooze = RegExp(r'\b(tunda|tundain|snooze)\b', caseSensitive: false);
final _delete = RegExp(
  r'\b(batal|batalkan|batalin|hapus|hapuskan|hapusin|cancel)\b'
  r'|\b(nggak|ngga|gak|ga|tidak|tak)\s+jadi\b',
  caseSensitive: false,
);
final _edit = RegExp(
  r'\b(ubah|ubahin|ganti|pindah|pindahkan|pindahin|geser|geserin|undur|'
  r'undurkan|majukan|mundurkan|reschedule|jadwal\s+ulang)\b',
  caseSensitive: false,
);
final _back = RegExp(
  r'\b(tadi|barusan|itu|tersebut|terakhir)\b',
  caseSensitive: false,
);
final _duration = RegExp(
  r'\b(\d{1,3})\s*(menit|mnt|jam)\b|\b(setengah\s+jam|sejam|satu\s+jam)\b',
  caseSensitive: false,
);
final _split = RegExp(r'\b(jadi|menjadi|ke)\b', caseSensitive: false);

const _noise = [
  'tolong',
  'dong',
  'ya',
  'aja',
  'saja',
  'deh',
  'yang',
  'kegiatan',
  'acara',
  'agenda',
  'pengingat',
  'jadwal',
  'nya',
  'aku',
  'saya',
  'sudah',
  'udah',
  'tandai',
  'tandain',
  'selesai',
  'beres',
  'kelar',
  'sampai',
  'hingga',
  'lagi',
  'semua',
  'untuk',
];

Duration? _durationIn(String lower) {
  final m = _duration.firstMatch(lower);
  if (m == null) return null;
  if (m[3] != null) {
    return m[3]!.startsWith('setengah')
        ? const Duration(minutes: 30)
        : const Duration(hours: 1);
  }
  final n = int.parse(m[1]!);
  return m[2]!.startsWith('jam') ? Duration(hours: n) : Duration(minutes: n);
}

/// Sisa kata setelah kata kerja, waktu, dan pengisi dibuang = judul target.
String _queryOf(String text, DateTime now) {
  // Kata "jadwal/kegiatan" dibuang dulu agar tidak dibaca sebagai
  // permintaan melihat agenda.
  var t = text.toLowerCase().replaceAll(
    RegExp(r'\b(agenda|jadwal|kegiatan|acara|pengingat)(ku|mu|nya)?\b'),
    ' ',
  );
  for (final p in [_doneWords, _snooze, _delete, _edit, _back, _duration]) {
    t = t.replaceAll(p, ' ');
  }
  // Ungkapan tanggal/jam dibuang lewat pengurai pembuatan pengingat.
  final title = interpret(t, now).title ?? '';
  var words = normalizeTitle(title).split(' ');
  words = [
    for (final w in words)
      if (w.length > 1 && !_noise.contains(w)) w,
  ];
  return words.join(' ');
}

/// Mengenali tindakan atas kegiatan yang ada. Null = bukan tindakan
/// (mungkin membuat pengingat atau melihat agenda).
ActionRequest? parseAction(String text, DateTime now) {
  final lower = text.toLowerCase().trim();
  ActionKind? kind;
  if (_done.hasMatch(lower)) {
    kind = ActionKind.done;
  } else if (_delete.hasMatch(lower)) {
    kind = ActionKind.delete;
  } else if (_snooze.hasMatch(lower) &&
      (!_split.hasMatch(lower) || _durationIn(lower) != null)) {
    // "tunda setor ke bank 30 menit": ada lama tunda → tunda, bukan pindah.
    kind = ActionKind.snooze;
  } else if (_edit.hasMatch(lower) || _snooze.hasMatch(lower)) {
    kind = ActionKind.edit;
  }
  if (kind == null) return null;

  // Ubah: bagian sebelum "jadi/ke" menunjuk kegiatan, sesudahnya waktu baru.
  var targetPart = lower;
  var newPart = '';
  if (kind == ActionKind.edit) {
    final m = _split.firstMatch(lower);
    if (m != null) {
      targetPart = lower.substring(0, m.start);
      newPart = lower.substring(m.end);
    }
  }
  final target = interpret(targetPart, now);
  final next = newPart.isEmpty ? null : interpret(newPart, now);
  final query = _queryOf(targetPart, now);
  return ActionRequest(
    kind: kind,
    query: query,
    refersBack: _back.hasMatch(lower) || query.isEmpty,
    targetDate: target.date,
    newDate: next?.date,
    newHour: next?.hour,
    newMinute: next?.minute ?? 0,
    newPeriod: next?.period,
    newExact24: next?.exact24 ?? false,
    snooze: kind == ActionKind.snooze
        ? (_durationIn(lower) ?? const Duration(minutes: 10))
        : null,
  );
}

/// Kegiatan yang cocok dengan [query]: semua kata ada di judul; bila tidak
/// ada, cukup satu kata. Urut: yang belum lewat dan terdekat lebih dulu.
List<Occurrence> matchTargets(
  ActionRequest r,
  List<Occurrence> candidates,
  DateTime now,
) {
  var pool = [
    for (final o in candidates)
      if (o.isActive) o,
  ];
  final d = r.targetDate;
  if (d != null) {
    pool = [
      for (final o in pool)
        if (dateOnly(o.start) == dateOnly(d)) o,
    ];
  }
  final words = r.query.split(' ').where((w) => w.isNotEmpty).toList();
  List<Occurrence> hits;
  if (words.isEmpty) {
    hits = pool;
  } else {
    bool hasAll(Occurrence o) {
      final t = normalizeTitle(o.title);
      return words.every(t.contains);
    }

    hits = pool.where(hasAll).toList();
    if (hits.isEmpty) {
      hits = pool.where((o) {
        final t = normalizeTitle(o.title);
        return words.any((w) => w.length >= 3 && t.contains(w));
      }).toList();
    }
  }
  int rank(Occurrence o) {
    final end = o.end ?? o.start;
    return end.isBefore(now) ? 1 : 0;
  }

  hits.sort((a, b) {
    final c = rank(a) - rank(b);
    if (c != 0) return c;
    final da = (a.start.difference(now)).abs();
    final db = (b.start.difference(now)).abs();
    return da.compareTo(db);
  });
  // Kegiatan berulang: cukup kemunculan terdekat per rangkaian.
  final seen = <String>{};
  return [
    for (final o in hits)
      if (seen.add(o.eventId)) o,
  ];
}

/// Jadwal baru untuk tindakan "ubah": tanggal dan/atau jam diganti,
/// lama kegiatan dipertahankan. Null bila jam masih ambigu.
EventSpec? rescheduled(EventSpec old, ActionRequest r) {
  final d = r.newDate ?? old.start;
  if (r.hasNewTime) {
    final h = r.resolvedNewHour;
    if (h == null) return null;
    final start = DateTime(d.year, d.month, d.day, h, r.newMinute);
    final end = old.allDay || old.end == null
        ? null
        : start.add(old.end!.difference(old.start));
    return old.copyWith(
      start: start,
      end: end,
      clearEnd: end == null,
      allDay: false,
      reminder: old.allDay ? ReminderOption.atStart : old.reminder,
    );
  }
  final start = DateTime(
    d.year,
    d.month,
    d.day,
    old.start.hour,
    old.start.minute,
  );
  final end = old.end?.add(start.difference(old.start));
  return old.copyWith(start: start, end: end);
}
