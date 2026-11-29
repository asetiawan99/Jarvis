/// Pembaca iCalendar (RFC 5545) subset untuk impor jadwal (PRD §13).
/// Hanya VEVENT yang dibaca; isi lain (alarm, to-do) diabaikan.
library;

/// Waktu dari properti ICS sebelum dikonversi ke zona perangkat.
class IcsDateTime {
  const IcsDateTime({
    required this.wall,
    this.isUtc = false,
    this.tzid,
    this.dateOnly = false,
  });

  /// Komponen jam dinding seperti tertulis di file (bukan instant).
  final DateTime wall;
  final bool isUtc;
  final String? tzid;
  final bool dateOnly;

  /// Kunci stabil untuk mencocokkan EXDATE / RECURRENCE-ID.
  String get key {
    String two(int v) => v.toString().padLeft(2, '0');
    final d = '${wall.year}${two(wall.month)}${two(wall.day)}';
    if (dateOnly) return d;
    return '${d}T${two(wall.hour)}${two(wall.minute)}${two(wall.second)}'
        '${isUtc ? 'Z' : ''}';
  }

  /// Kunci tanggal saja, untuk EXDATE bertipe DATE.
  String get dateKey => key.substring(0, 8);
}

class IcsEvent {
  IcsEvent({
    required this.lineNumber,
    this.uid,
    this.summary = '',
    this.description = '',
    this.location = '',
    this.start,
    this.end,
    this.duration,
    this.rrule,
    this.exdates = const [],
    this.recurrenceId,
    this.cancelled = false,
  });

  /// Baris BEGIN:VEVENT di file (untuk lokasi sumber).
  final int lineNumber;
  final String? uid;
  final String summary;
  final String description;
  final String location;
  final IcsDateTime? start;
  final IcsDateTime? end;
  final Duration? duration;

  /// Isi RRULE tanpa awalan, mis. `FREQ=WEEKLY;BYDAY=MO`.
  final String? rrule;
  final List<IcsDateTime> exdates;
  final IcsDateTime? recurrenceId;
  final bool cancelled;

  bool get isOverride => recurrenceId != null;
}

class IcsParseException implements Exception {
  const IcsParseException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Menggabungkan baris terlipat (CRLF + spasi/tab) per RFC 5545 §3.1.
List<(int, String)> _unfold(String text) {
  final raw = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n');
  final out = <(int, String)>[];
  for (var i = 0; i < raw.length; i++) {
    final line = raw[i];
    if ((line.startsWith(' ') || line.startsWith('\t')) && out.isNotEmpty) {
      final (n, prev) = out.removeLast();
      out.add((n, prev + line.substring(1)));
    } else if (line.isNotEmpty) {
      out.add((i + 1, line));
    }
  }
  return out;
}

String _unescape(String v) => v
    .replaceAll(r'\n', '\n')
    .replaceAll(r'\N', '\n')
    .replaceAll(r'\,', ',')
    .replaceAll(r'\;', ';')
    .replaceAll(r'\\', r'\');

/// (nama, parameter, nilai)
(String, Map<String, String>, String)? _property(String line) {
  // Titik dua pertama di luar tanda kutip memisahkan nama+param dan nilai.
  var inQuote = false;
  var colon = -1;
  for (var i = 0; i < line.length; i++) {
    final c = line[i];
    if (c == '"') inQuote = !inQuote;
    if (c == ':' && !inQuote) {
      colon = i;
      break;
    }
  }
  if (colon < 0) return null;
  final head = line.substring(0, colon).split(';');
  final params = <String, String>{};
  for (final p in head.skip(1)) {
    final eq = p.indexOf('=');
    if (eq > 0) {
      params[p.substring(0, eq).toUpperCase()] = p
          .substring(eq + 1)
          .replaceAll('"', '');
    }
  }
  return (head.first.toUpperCase(), params, line.substring(colon + 1));
}

IcsDateTime? parseIcsDateTime(String value, Map<String, String> params) {
  final v = value.trim();
  final dateOnly = params['VALUE'] == 'DATE' || RegExp(r'^\d{8}$').hasMatch(v);
  final m = RegExp(r'^(\d{4})(\d{2})(\d{2})(?:T(\d{2})(\d{2})(\d{2})?(Z)?)?$')
      .firstMatch(v);
  if (m == null) return null;
  final wall = DateTime(
    int.parse(m[1]!),
    int.parse(m[2]!),
    int.parse(m[3]!),
    m[4] == null ? 0 : int.parse(m[4]!),
    m[5] == null ? 0 : int.parse(m[5]!),
    m[6] == null ? 0 : int.parse(m[6]!),
  );
  return IcsDateTime(
    wall: wall,
    isUtc: m[7] != null,
    tzid: params['TZID'],
    dateOnly: dateOnly && m[4] == null,
  );
}

/// DURATION seperti `PT1H30M`, `P1D`, `P1W`.
Duration? parseIcsDuration(String value) {
  final m = RegExp(
    r'^([+-])?P(?:(\d+)W)?(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?$',
  ).firstMatch(value.trim());
  if (m == null) return null;
  int g(int i) => m[i] == null ? 0 : int.parse(m[i]!);
  final d = Duration(
    days: g(2) * 7 + g(3),
    hours: g(4),
    minutes: g(5),
    seconds: g(6),
  );
  return m[1] == '-' ? -d : d;
}

/// Membaca semua VEVENT. Kejadian tanpa DTSTART tetap dikembalikan agar
/// bisa ditandai bermasalah, bukan dibuang diam-diam.
List<IcsEvent> parseIcs(String text) {
  final lines = _unfold(text);
  if (!lines.any((l) => l.$2.toUpperCase().startsWith('BEGIN:VCALENDAR'))) {
    throw const IcsParseException('Bukan file kalender (VCALENDAR).');
  }
  final events = <IcsEvent>[];
  Map<String, Object?>? cur;
  var depth = 0; // komponen bersarang di dalam VEVENT (VALARM)
  for (final (n, line) in lines) {
    final upper = line.toUpperCase();
    if (upper == 'BEGIN:VEVENT') {
      cur = {'line': n, 'exdates': <IcsDateTime>[]};
      depth = 0;
      continue;
    }
    if (cur == null) continue;
    if (upper.startsWith('BEGIN:')) {
      depth++;
      continue;
    }
    if (upper.startsWith('END:') && upper != 'END:VEVENT') {
      depth--;
      continue;
    }
    if (upper == 'END:VEVENT') {
      events.add(
        IcsEvent(
          lineNumber: cur['line']! as int,
          uid: cur['UID'] as String?,
          summary: (cur['SUMMARY'] as String?) ?? '',
          description: (cur['DESCRIPTION'] as String?) ?? '',
          location: (cur['LOCATION'] as String?) ?? '',
          start: cur['DTSTART'] as IcsDateTime?,
          end: cur['DTEND'] as IcsDateTime?,
          duration: cur['DURATION'] as Duration?,
          rrule: cur['RRULE'] as String?,
          exdates: cur['exdates']! as List<IcsDateTime>,
          recurrenceId: cur['RECURRENCE-ID'] as IcsDateTime?,
          cancelled: (cur['STATUS'] as String?)?.toUpperCase() == 'CANCELLED',
        ),
      );
      cur = null;
      continue;
    }
    if (depth > 0) continue;
    final prop = _property(line);
    if (prop == null) continue;
    final (name, params, value) = prop;
    switch (name) {
      case 'UID' || 'STATUS' || 'RRULE':
        cur[name] = value.trim();
      case 'SUMMARY' || 'DESCRIPTION' || 'LOCATION':
        cur[name] = _unescape(value).trim();
      case 'DTSTART' || 'DTEND' || 'RECURRENCE-ID':
        cur[name] = parseIcsDateTime(value, params);
      case 'DURATION':
        cur[name] = parseIcsDuration(value);
      case 'EXDATE':
        final list = cur['exdates']! as List<IcsDateTime>;
        for (final v in value.split(',')) {
          final d = parseIcsDateTime(v, params);
          if (d != null) list.add(d);
        }
    }
  }
  return events;
}
