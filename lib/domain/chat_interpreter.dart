import 'clock.dart';
import 'models.dart';

/// Pengenal pola sederhana untuk SIMULASI chat Tahap A.
///
/// Bukan model AI. Hanya mengenali "buat pengingat" dan "lihat agenda"
/// dengan tanggal/jam eksplisit. Aturan PRD §11 yang sudah diterapkan:
/// - "jam 8" tanpa pagi/malam wajib ditanyakan, tidak ditebak;
/// - tanggal relatif dihitung dari jam perangkat, bukan pengetahuan model;
/// - informasi kurang ditanyakan.
enum ChatIntent { create, query, unknown }

enum DayPeriod {
  pagi('pagi'),
  siang('siang'),
  sore('sore'),
  malam('malam');

  const DayPeriod(this.word);
  final String word;
}

class Interpretation {
  const Interpretation({
    required this.intent,
    this.title,
    this.date,
    this.hour,
    this.minute = 0,
    this.period,
    this.category,
  });

  final ChatIntent intent;
  final String? title;
  final DateTime? date;

  /// Jam seperti diketik (0–23). Bisa ambigu bila 1–12 tanpa [period].
  final int? hour;
  final int minute;
  final DayPeriod? period;
  final Category? category;

  /// Jam 24-an bila sudah pasti, null bila belum ada atau ambigu.
  int? get resolvedHour => resolveHour(hour, period);

  bool get hourAmbiguous => hour != null && resolvedHour == null;

  bool get hasTitle => title != null && title!.trim().isNotEmpty;

  bool get isComplete => hasTitle && date != null && resolvedHour != null;

  /// Menggabungkan jawaban lanjutan ke draf yang sedang ditanyakan.
  Interpretation mergeAnswer(Interpretation answer, String rawText) {
    final needsTitle = !hasTitle && date != null && hour != null;
    return Interpretation(
      intent: ChatIntent.create,
      title: hasTitle
          ? title
          : (answer.hasTitle ? answer.title : (needsTitle ? rawText : null)),
      date: date ?? answer.date,
      hour: answer.hour ?? hour,
      minute: answer.hour != null ? answer.minute : minute,
      period: answer.period ?? period,
      category: category ?? answer.category,
    );
  }

  /// Pertanyaan klarifikasi berikutnya, atau null bila lengkap.
  Clarification? nextQuestion() {
    if (date == null) {
      return const Clarification('Untuk tanggal berapa?', [
        'Hari ini',
        'Besok',
        'Lusa',
      ]);
    }
    if (hour == null) {
      return const Clarification(
        'Jam berapa? Tulis misalnya "jam 08.00" atau "jam 7 malam".',
        [],
      );
    }
    if (hourAmbiguous) {
      final h = hour!;
      final morning = h == 12 ? 0 : h;
      final evening = h == 12 ? 12 : h + 12;
      return Clarification('Jam $h pagi atau malam?', [
        'Pagi (${_hhmm(morning, minute)})',
        h == 12
            ? 'Siang (${_hhmm(evening, minute)})'
            : 'Malam (${_hhmm(evening, minute)})',
      ]);
    }
    if (!hasTitle) {
      return const Clarification('Apa nama kegiatannya?', []);
    }
    return null;
  }

  EventSpec toSpec({required String zoneLabel}) {
    final d = date!;
    return EventSpec(
      title: title!.trim(),
      category: category ?? Category.pribadi,
      start: DateTime(d.year, d.month, d.day, resolvedHour!, minute),
      zoneLabel: zoneLabel,
    );
  }
}

class Clarification {
  const Clarification(this.question, this.quickReplies);

  final String question;
  final List<String> quickReplies;
}

String _hhmm(int h, int m) =>
    '${h.toString().padLeft(2, '0')}.${m.toString().padLeft(2, '0')}';

/// Mengubah jam dan bagian hari menjadi jam 24-an. Null bila ambigu.
int? resolveHour(int? hour, DayPeriod? period) {
  if (hour == null || hour < 0 || hour > 23) return null;
  if (hour == 0 || hour > 12) return hour;
  switch (period) {
    case null:
      return null; // 1–12 tanpa konteks: tanyakan (PRD §11)
    case DayPeriod.pagi:
      return hour == 12 ? 0 : hour;
    case DayPeriod.siang:
      return hour == 12 || hour >= 10 ? hour : hour + 12;
    case DayPeriod.sore:
      return hour == 12 ? null : hour + 12;
    case DayPeriod.malam:
      return hour == 12 ? null : hour + 12;
  }
}

const _dayWords = {
  'senin': DateTime.monday,
  'selasa': DateTime.tuesday,
  'rabu': DateTime.wednesday,
  'kamis': DateTime.thursday,
  'jumat': DateTime.friday,
  "jum'at": DateTime.friday,
  'sabtu': DateTime.saturday,
  'minggu': DateTime.sunday,
};

const _fillerWords = [
  'tolong',
  'ingatkan',
  'ingetin',
  'ingatin',
  'ingatkan aku',
  'buatkan',
  'buat',
  'tambahkan',
  'tambah',
  'jadwalkan',
  'pengingat',
  'aku',
  'saya',
  'untuk',
  'dong',
  'ya',
  'pada',
  'di',
];

final _timePattern = RegExp(
  r'\b(?:jam|pukul)\s*(\d{1,2})(?:[.:](\d{2}))?\b',
  caseSensitive: false,
);
final _periodPattern = RegExp(
  r'\b(pagi|siang|sore|malam)\b',
  caseSensitive: false,
);
final _relativePattern = RegExp(
  r'\b(hari ini|besok|lusa|nanti|(?:pagi|siang|sore|malam) ini)\b',
  caseSensitive: false,
);
final _dayPattern = RegExp(
  "\\b(senin|selasa|rabu|kamis|jum'?at|sabtu|minggu)\\b",
  caseSensitive: false,
);
const _monthWords = {
  'jan': 1,
  'feb': 2,
  'mar': 3,
  'apr': 4,
  'mei': 5,
  'jun': 6,
  'jul': 7,
  'agu': 8,
  'agt': 8,
  'sep': 9,
  'okt': 10,
  'nov': 11,
  'des': 12,
};
final _explicitDatePattern = RegExp(
  r'\b(?:tanggal\s+|tgl\.?\s*)?(\d{1,2})\s+(januari|jan|februari|feb|maret|mar|april|apr|mei|juni|jun|juli|jul|agustus|agu|agt|september|sep|oktober|okt|november|nov|desember|des)\b(?:\s+(\d{4}))?',
  caseSensitive: false,
);
final _dayOfMonthPattern = RegExp(
  r'\b(?:tanggal|tgl\.?)\s*(\d{1,2})\b',
  caseSensitive: false,
);
final _queryPattern = RegExp(
  r'\b(agenda|jadwal|kegiatan)(ku|mu|nya)?\b',
  caseSensitive: false,
);
final _createVerbPattern = RegExp(
  r'\b(ingatkan|ingetin|ingatin|buat|buatkan|tambah|tambahkan|jadwalkan)\b',
  caseSensitive: false,
);

const _categoryKeywords = <Category, List<String>>{
  Category.kuliah: [
    'kuliah',
    'kelas',
    'tugas',
    'ujian',
    'dosen',
    'belajar',
    'praktikum',
    'skripsi',
  ],
  Category.pekerjaan: [
    'kerja',
    'kantor',
    'inspeksi',
    'shift',
    'rapat',
    'meeting',
    'klien',
    'laporan',
    'audit',
  ],
};

/// Perintah yang jelas bagi pengenal pola: ada kata kerja perintah
/// ("ingatkan", "buat", …) beserta tanggal dan jam. Kalimat lain boleh
/// diteruskan ke model lokal bila tersedia (PRD §11).
bool patternConfident(String text, Interpretation parsed) =>
    parsed.intent == ChatIntent.query ||
    (parsed.intent == ChatIntent.create &&
        _createVerbPattern.hasMatch(text.toLowerCase()) &&
        parsed.date != null &&
        parsed.hour != null);

Interpretation interpret(String text, DateTime now) {
  final raw = text.trim();
  final lower = raw.toLowerCase();
  final today = dateOnly(now);

  DateTime? date;
  final rel = _relativePattern.firstMatch(lower);
  if (rel != null) {
    final offset = switch (rel.group(1)) {
      'besok' => 1,
      'lusa' => 2,
      _ => 0,
    };
    date = DateTime(today.year, today.month, today.day + offset);
  } else if (_explicitDatePattern.firstMatch(lower) case final em?) {
    // "5 Desember (2026)". Tanpa tahun: tahun ini, atau tahun depan bila
    // tanggal itu sudah lewat.
    final d = int.parse(em.group(1)!);
    final mo = _monthWords[em.group(2)!.substring(0, 3)]!;
    final y = em.group(3) == null ? null : int.parse(em.group(3)!);
    var candidate = DateTime(y ?? today.year, mo, d);
    if (y == null && candidate.isBefore(today)) {
      candidate = DateTime(today.year + 1, mo, d);
    }
    if (candidate.month == mo && candidate.day == d) date = candidate;
  } else if (_dayOfMonthPattern.firstMatch(lower) case final dmm?) {
    // "tanggal 5": bulan ini, atau bulan depan bila sudah lewat.
    final d = int.parse(dmm.group(1)!);
    var candidate = DateTime(today.year, today.month, d);
    if (candidate.isBefore(today)) {
      candidate = DateTime(today.year, today.month + 1, d);
    }
    if (d >= 1 && d <= 31 && candidate.day == d) date = candidate;
  } else {
    final dm = _dayPattern.firstMatch(lower);
    if (dm != null) {
      final target = _dayWords[dm.group(1)!] ?? DateTime.friday;
      var diff = (target - today.weekday) % 7;
      if (diff == 0) diff = 7; // nama hari = hari itu berikutnya
      date = DateTime(today.year, today.month, today.day + diff);
    }
  }

  int? hour;
  var minute = 0;
  final tm = _timePattern.firstMatch(lower);
  if (tm != null) {
    hour = int.parse(tm.group(1)!);
    minute = int.tryParse(tm.group(2) ?? '') ?? 0;
    if (hour > 23 || minute > 59) {
      hour = null;
      minute = 0;
    }
  }

  DayPeriod? period;
  final pm = _periodPattern.firstMatch(lower);
  if (pm != null) {
    period = DayPeriod.values.firstWhere((p) => p.word == pm.group(1));
  }

  final isQuery =
      _queryPattern.hasMatch(lower) &&
      !_createVerbPattern.hasMatch(lower) &&
      tm == null;
  if (isQuery) {
    return Interpretation(intent: ChatIntent.query, date: date ?? today);
  }

  Category? category;
  for (final entry in _categoryKeywords.entries) {
    if (entry.value.any((k) => RegExp('\\b$k').hasMatch(lower))) {
      category = entry.key;
      break;
    }
  }

  var title = raw
      .replaceAll(RegExp(r'\([^)]*\)'), ' ') // "(08.00)" pada pilihan cepat
      .replaceAll(_timePattern, ' ')
      .replaceAll(_relativePattern, ' ')
      .replaceAll(_periodPattern, ' ')
      .replaceAll(_explicitDatePattern, ' ')
      .replaceAll(_dayOfMonthPattern, ' ')
      .replaceAll(_dayPattern, ' ')
      .replaceAll(RegExp(r'\bnanti\b', caseSensitive: false), ' ');
  for (final word in _fillerWords) {
    title = title.replaceAll(
      RegExp('\\b${RegExp.escape(word)}\\b', caseSensitive: false),
      ' ',
    );
  }
  title = title.replaceAll(RegExp(r'[,.!?]+'), ' ').trim();
  title = title.replaceAll(RegExp(r'\s+'), ' ');

  final onlyAnswer = title.isEmpty;
  final mentionsSomething =
      date != null || hour != null || period != null || !onlyAnswer;
  if (!mentionsSomething) {
    return const Interpretation(intent: ChatIntent.unknown);
  }

  return Interpretation(
    intent: ChatIntent.create,
    title: title.isEmpty ? null : title[0].toUpperCase() + title.substring(1),
    date: date,
    hour: hour,
    minute: minute,
    period: period,
    category: category,
  );
}
