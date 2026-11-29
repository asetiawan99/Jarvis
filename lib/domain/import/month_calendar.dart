import 'dart:math';

import 'date_text.dart';
import 'layout_table.dart';

/// Membaca halaman kalender bulanan (kalender pendidikan, kalender dinding):
/// judul bulan + tahun, baris nama hari, kotak per tanggal berisi kegiatan,
/// dan daftar di samping kalender. Susunan ditebak dari POSISI teks
/// (PDF teks atau OCR), jadi hasilnya tetap ditinjau pengguna (PRD §13).

/// Satu kegiatan yang terbaca dari kotak kalender atau daftar samping.
class CalendarEntry {
  const CalendarEntry({
    required this.title,
    required this.dates,
    required this.location,
    this.time,
    this.fromList = false,
    this.listHeading = '',
    this.spanGuessed = false,
  });

  final String title;

  /// Tanggal yang dicakup (urut). Lebih dari satu bila tulisannya melebar
  /// melintasi beberapa kotak.
  final List<DateTime> dates;

  /// Lokasi sumber, mis. "Hal 1!5 Jan".
  final String location;

  /// Jam yang tertulis di kotak ("08.00-10.00"), bila ada.
  final ((int, int), (int, int)?)? time;

  /// Dari daftar di samping kalender (bukan kotak tanggal).
  final bool fromList;
  final String listHeading;

  /// Rentang beberapa hari ditebak dari lebar tulisan.
  final bool spanGuessed;
}

/// Kotak satu tanggal pada halaman (koordinat sama dengan teks).
class CalendarCellBox {
  const CalendarCellBox(
    this.date,
    this.left,
    this.top,
    this.right,
    this.bottom,
  );

  final DateTime date;
  final double left;
  final double top;
  final double right;
  final double bottom;
}

class MonthCalendarPage {
  const MonthCalendarPage({
    required this.name,
    required this.year,
    required this.month,
    required this.entries,
    required this.cells,
    this.yearGuessed = false,
  });

  /// Nama bagian sumber, mis. "Hal 3".
  final String name;
  final int year;
  final int month;

  /// Tahun tidak tertulis; diambil dari tahun halaman lain/tahun berjalan.
  final bool yearGuessed;
  final List<CalendarEntry> entries;
  final List<CalendarCellBox> cells;
}

const _monthNames = {
  'JANUARI': 1,
  'JANUARY': 1,
  'FEBRUARI': 2,
  'PEBRUARI': 2,
  'FEBRUARY': 2,
  'MARET': 3,
  'MARCH': 3,
  'APRIL': 4,
  'MEI': 5,
  'MAY': 5,
  'JUNI': 6,
  'JUNE': 6,
  'JULI': 7,
  'JULY': 7,
  'AGUSTUS': 8,
  'AUGUST': 8,
  'SEPTEMBER': 9,
  'OKTOBER': 10,
  'OCTOBER': 10,
  'NOVEMBER': 11,
  'NOPEMBER': 11,
  'DESEMBER': 12,
  'DECEMBER': 12,
};

const _monthShort = {
  'JAN': 1,
  'FEB': 2,
  'PEB': 2,
  'MAR': 3,
  'APR': 4,
  'MEI': 5,
  'MAY': 5,
  'JUN': 6,
  'JUL': 7,
  'AGU': 8,
  'AGS': 8,
  'AGT': 8,
  'AUG': 8,
  'SEP': 9,
  'OKT': 10,
  'OCT': 10,
  'NOV': 11,
  'NOP': 11,
  'DES': 12,
  'DEC': 12,
};

/// Nama hari → [DateTime.weekday]. Nama panjang dicoba lebih dulu.
const _dayNames = <(String, int)>[
  ('MINGGU', DateTime.sunday),
  ('SUNDAY', DateTime.sunday),
  ('AHAD', DateTime.sunday),
  ('SENIN', DateTime.monday),
  ('MONDAY', DateTime.monday),
  ('SELASA', DateTime.tuesday),
  ('TUESDAY', DateTime.tuesday),
  ('RABU', DateTime.wednesday),
  ('WEDNESDAY', DateTime.wednesday),
  ('KAMIS', DateTime.thursday),
  ('THURSDAY', DateTime.thursday),
  ('JUMAT', DateTime.friday),
  ('FRIDAY', DateTime.friday),
  ('SABTU', DateTime.saturday),
  ('SATURDAY', DateTime.saturday),
  ('MIN', DateTime.sunday),
  ('SUN', DateTime.sunday),
  ('SEN', DateTime.monday),
  ('MON', DateTime.monday),
  ('SEL', DateTime.tuesday),
  ('TUE', DateTime.tuesday),
  ('RAB', DateTime.wednesday),
  ('WED', DateTime.wednesday),
  ('KAM', DateTime.thursday),
  ('THU', DateTime.thursday),
  ('JUM', DateTime.friday),
  ('FRI', DateTime.friday),
  ('SAB', DateTime.saturday),
  ('SAT', DateTime.saturday),
];

const _shortMonthLabel = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

String calendarDateLabel(DateTime d) =>
    '${d.day} ${_shortMonthLabel[d.month - 1]}';

/// Membersihkan teks dari PDF: tanda petik yang rusak (�) dan spasi ganda.
String cleanCalendarText(String s) => s
    .replaceAll('�', '’')
    .replaceAll(RegExp(r'^[•·▪\-–*]+\s*'), '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

double _median(List<double> xs) {
  if (xs.isEmpty) return 0;
  final s = [...xs]..sort();
  return s[s.length ~/ 2];
}

/// Kata dikelompokkan per baris (titik tengah vertikal), urut kiri → kanan.
List<List<TextBox>> _lines(List<TextBox> words) {
  final sorted = [...words]..sort((a, b) => a.centerY.compareTo(b.centerY));
  final lines = <List<TextBox>>[];
  final maxH = words.isEmpty ? 0.0 : words.map((w) => w.height).reduce(max);
  for (final w in sorted) {
    List<TextBox>? into;
    // Baris terdekat (dari yang terakhir) dengan ukuran huruf serupa; judul
    // besar dan daftar kecil yang sejajar tetap baris berbeda.
    for (var i = lines.length - 1; i >= 0; i--) {
      final l = lines[i];
      final cy = l.map((x) => x.centerY).reduce((a, b) => a + b) / l.length;
      if (w.centerY - cy > maxH) break;
      final lh = _median(l.map((x) => x.height).toList());
      final h = min(w.height, lh);
      final similar = max(w.height, lh) <= h * 1.6;
      if (similar && (w.centerY - cy).abs() <= h * 0.5) {
        into = l;
        break;
      }
    }
    if (into != null) {
      into.add(w);
    } else {
      lines.add([w]);
    }
  }
  lines.sort(
    (a, b) => a
        .map((x) => x.centerY)
        .reduce(min)
        .compareTo(b.map((x) => x.centerY).reduce(min)),
  );
  for (final l in lines) {
    l.sort((a, b) => a.left.compareTo(b.left));
  }
  return lines;
}

/// Teks satu baris. Huruf yang ditulis renggang ("J A N U A R I") disatukan;
/// celah lebar di antaranya tetap jadi spasi.
String _lineText(List<TextBox> line) {
  // Celah antarhuruf tunggal yang biasa; celah jauh lebih lebar = spasi.
  final letterGaps = <double>[
    for (var i = 1; i < line.length; i++)
      if (line[i].text.length == 1 && line[i - 1].text.length == 1)
        line[i].left - line[i - 1].right,
  ];
  final usual = _median(letterGaps);
  final b = StringBuffer();
  for (var i = 0; i < line.length; i++) {
    final w = line[i];
    if (i > 0) {
      final p = line[i - 1];
      final gap = w.left - p.right;
      final letters = p.text.length == 1 && w.text.length == 1;
      final h = max(w.height, p.height);
      final joined =
          letters && gap < h * 0.9 && gap < max(usual, 0) * 2 + h * 0.15;
      if (!joined) b.write(' ');
    }
    b.write(w.text);
  }
  return b.toString();
}

String _letters(String s) => s.toUpperCase().replaceAll(RegExp('[^A-Z]'), '');

/// Huruf baris beserta posisi x masing-masing (untuk menemukan nama hari).
List<(String, double)> _charPositions(List<TextBox> line) {
  final out = <(String, double)>[];
  for (final w in line) {
    final t = w.text.toUpperCase();
    final n = t.length;
    for (var i = 0; i < n; i++) {
      final ch = t[i];
      if (!RegExp('[A-Z]').hasMatch(ch)) continue;
      final x = w.left + (w.right - w.left) * (i + 0.5) / n;
      out.add((ch, x));
    }
  }
  return out;
}

/// Kolom hari dari baris judul hari: (weekday, tengah x). Null bila baris
/// ini bukan baris nama hari lengkap.
List<(int, double)>? _weekdayColumns(List<TextBox> line) {
  final chars = _charPositions(line);
  final s = chars.map((c) => c.$1).join();
  // (weekday, x tengah, indeks huruf awal, indeks huruf akhir)
  final found = <(int, double, int, int)>[];
  var i = 0;
  while (i < s.length) {
    (String, int)? hit;
    for (final d in _dayNames) {
      if (s.startsWith(d.$1, i)) {
        hit = d;
        break;
      }
    }
    if (hit == null) {
      i++;
      continue;
    }
    final end = i + hit.$1.length - 1;
    found.add((hit.$2, (chars[i].$2 + chars[end].$2) / 2, i, end));
    i = end + 1;
  }
  // Cari 7 nama hari berurutan seperti kalender (Minggu→Sabtu atau
  // Senin→Minggu) yang rapat; teks lain di baris yang sama diabaikan.
  for (var a = 0; a + 7 <= found.length; a++) {
    final w = found.sublist(a, a + 7);
    var ok = w.map((f) => f.$1).toSet().length == 7;
    for (var k = 1; ok && k < 7; k++) {
      ok = w[k].$1 % 7 == (w[k - 1].$1 % 7 + 1) % 7;
    }
    var gaps = 0;
    for (var k = 1; ok && k < 7; k++) {
      gaps += w[k].$3 - w[k - 1].$4 - 1;
    }
    if (ok && gaps <= 4) return [for (final f in w) (f.$1, f.$2)];
  }
  return null;
}

/// Membaca satu halaman. Null bila halaman ini bukan kalender bulanan.
MonthCalendarPage? readMonthCalendar(
  List<TextBox> boxes, {
  required String name,
  int? fallbackYear,
}) {
  final words = [
    for (final b in boxes)
      if (b.text.trim().isNotEmpty && b.height > 0) b,
  ];
  if (words.length < 20) return null;
  final lines = _lines(words);

  // 1. Baris nama hari.
  List<(int, double)>? columns;
  List<TextBox>? headerLine;
  for (final l in lines) {
    final c = _weekdayColumns(l);
    if (c != null) {
      columns = c;
      headerLine = l;
      break;
    }
  }
  if (columns == null || headerLine == null) return null;
  final centers = columns.map((c) => c.$2).toList();
  final colWidth = _median([
    for (var k = 1; k < 7; k++) centers[k] - centers[k - 1],
  ]);
  if (colWidth <= 0) return null;
  final gridLeft = centers.first - colWidth / 2;
  final gridRight = centers.last + colWidth / 2;
  final headerBottom = headerLine.map((w) => w.bottom).reduce(max);
  int? columnAt(double x) {
    if (x < gridLeft || x >= gridRight) return null;
    return ((x - gridLeft) / colWidth).floor().clamp(0, 6);
  }

  // 2. Bulan dan tahun (judul terbesar di atas grid).
  int? month;
  double monthHeight = 0;
  TextBox? monthBox;
  for (final l in lines) {
    final m = _monthNames[_letters(_lineText(l))];
    if (m == null) continue;
    final h = l.map((w) => w.height).reduce(max);
    if (h > monthHeight) {
      month = m;
      monthHeight = h;
      monthBox = TextBox(
        '',
        l.first.left,
        l.map((w) => w.top).reduce(min),
        l.last.right,
        l.map((w) => w.bottom).reduce(max),
      );
    }
  }
  if (month == null || monthBox == null) return null;
  int? year;
  var bestDist = double.infinity;
  for (final w in words) {
    final t = w.text.trim();
    if (!RegExp(r'^(19|20)\d\d$').hasMatch(t)) continue;
    final dx = (w.left + w.right) / 2 - (monthBox.left + monthBox.right) / 2;
    final dy = w.centerY - monthBox.centerY;
    final dist = sqrt(dx * dx + dy * dy);
    if (dist < bestDist) {
      bestDist = dist;
      year = int.parse(t);
    }
  }
  final yearGuessed = year == null;
  year ??= fallbackYear ?? DateTime.now().year;

  // 3. Posisi tiap tanggal: kolom pasti dari hari; baris dari angka tanggal.
  final daysInMonth = DateTime(year, month + 1, 0).day;
  final firstCol = columns.indexWhere(
    (c) => c.$1 == DateTime(year!, month!, 1).weekday,
  );
  int colOf(int d) => (firstCol + d - 1) % 7;
  int rowOf(int d) => (firstCol + d - 1) ~/ 7;
  final numbers = <int, List<TextBox>>{};
  for (final w in words) {
    final t = w.text.trim();
    if (!RegExp(r'^\d{1,2}$').hasMatch(t)) continue;
    if (w.top < headerBottom - w.height * 0.2) continue;
    final d = int.parse(t);
    if (d < 1 || d > daysInMonth) continue;
    if (columnAt((w.left + w.right) / 2) != colOf(d)) continue;
    numbers.putIfAbsent(d, () => []).add(w);
  }
  // Baris dari tanggal yang angkanya hanya muncul sekali di kolomnya.
  final rowsCount = rowOf(daysInMonth) + 1;
  final anchorTops = <int, List<double>>{};
  for (final e in numbers.entries) {
    if (e.value.length == 1) {
      anchorTops.putIfAbsent(rowOf(e.key), () => []).add(e.value.single.top);
    }
  }
  if (anchorTops.length < 3) return null;
  final rowTop = <int, double>{
    for (final e in anchorTops.entries) e.key: _median(e.value),
  };
  final known = rowTop.keys.toList()..sort();
  final steps = <double>[
    for (var i = 1; i < known.length; i++)
      (rowTop[known[i]]! - rowTop[known[i - 1]]!) / (known[i] - known[i - 1]),
  ];
  final rowHeight = _median(steps);
  if (rowHeight <= 0) return null;
  // Baris ke-6 yang "menumpang" di baris ke-5 (23/30, 24/31): angkanya
  // kurang dari satu tinggi baris di bawah baris sebelumnya.
  final bandOfRow = <int, int>{};
  var bands = 0;
  for (var r = 0; r < rowsCount; r++) {
    final prev = rowTop[r - 1];
    final cur = rowTop[r];
    if (r > 0 && prev != null && cur != null && cur - prev < rowHeight * 0.9) {
      bandOfRow[r] = bandOfRow[r - 1]!;
    } else {
      bandOfRow[r] = bands++;
    }
  }
  // Grid rata: posisi baris = awal + nomor baris × tinggi baris (median),
  // agar satu baris yang angkanya tergeser tidak menggeser batas kotak.
  final starts = <double>[
    for (final r in known) rowTop[r]! - bandOfRow[r]! * rowHeight,
  ];
  final origin = _median(starts);
  final bandTop = <int, double>{
    for (var b = 0; b < bands; b++) b: origin + b * rowHeight,
  };
  for (var r = 0; r < rowsCount; r++) {
    rowTop[r] ??= bandTop[bandOfRow[r]!]!;
  }
  // Angka tanggal ada di atas kotak; batas kotak sedikit di atas angka.
  final numberHeight = _median([
    for (final l in numbers.values)
      for (final w in l) w.height,
  ]);
  final pad = min(numberHeight * 0.5, rowHeight * 0.1);
  double bandStart(int b) => bandTop[b]! - pad;
  double bandEnd(int b) => b + 1 < bands
      ? bandTop[b + 1]! - pad
      : bandTop[b]! - pad + rowHeight * 1.02;
  int? bandAt(double y) {
    for (var b = 0; b < bands; b++) {
      if (y >= bandStart(b) && y < bandEnd(b)) return b;
    }
    return null;
  }

  // Angka tanggal yang dipakai; sisanya (mis. "RAPAT 1") tetap teks.
  final dayWord = <TextBox, int>{};
  for (var d = 1; d <= daysInMonth; d++) {
    final cands = numbers[d] ?? const [];
    final target = rowTop[rowOf(d)]!;
    TextBox? best;
    for (final c in cands) {
      if ((c.top - target).abs() > rowHeight * 0.6) continue;
      if (best == null || (c.top - target).abs() < (best.top - target).abs()) {
        best = c;
      }
    }
    if (best == null && bandOfRow[rowOf(d)] != rowOf(d) && cands.isNotEmpty) {
      best = cands.last;
    }
    if (best != null) dayWord[best] = d;
  }

  DateTime dateOf(int d) => DateTime(year!, month!, d);
  // Tanggal per kotak (band, kolom); kotak bersama berisi dua tanggal.
  final cellDays = <(int, int), List<int>>{};
  for (var d = 1; d <= daysInMonth; d++) {
    cellDays.putIfAbsent((bandOfRow[rowOf(d)]!, colOf(d)), () => []).add(d);
  }
  final cells = [
    for (var d = 1; d <= daysInMonth; d++)
      CalendarCellBox(
        dateOf(d),
        gridLeft + colOf(d) * colWidth,
        bandStart(bandOfRow[rowOf(d)]!),
        gridLeft + (colOf(d) + 1) * colWidth,
        bandEnd(bandOfRow[rowOf(d)]!),
      ),
  ];

  // 4. Teks di dalam grid → blok kegiatan.
  final gridTop = bandStart(0);
  final gridBottom = bandEnd(bands - 1);
  final inGrid = <TextBox>[];
  final outside = <TextBox>[];
  final headerSet = headerLine.toSet();
  for (final w in words) {
    if (headerSet.contains(w) || dayWord.containsKey(w)) continue;
    final cx = (w.left + w.right) / 2;
    if (cx >= gridLeft &&
        cx < gridRight &&
        w.centerY >= gridTop &&
        w.centerY < gridBottom) {
      inGrid.add(w);
    } else if (w.bottom > headerBottom || cx >= gridRight || cx < gridLeft) {
      outside.add(w);
    }
  }

  final entries = <CalendarEntry>[];
  for (var b = 0; b < bands; b++) {
    final bandWords = [
      for (final w in inGrid)
        if (bandAt(w.centerY) == b) w,
    ];
    // Potongan teks: baris dipecah pada celah lebar.
    final pieces = <_Piece>[];
    for (final l in _lines(bandWords)) {
      var cur = <TextBox>[];
      var bulletNext = false;
      for (final w0 in l) {
        // Tanda poin memulai kegiatan baru di kotak yang sama.
        if (RegExp(r'^[•·▪]+$').hasMatch(w0.text)) {
          if (cur.isNotEmpty) pieces.add(_Piece(cur));
          cur = [];
          bulletNext = true;
          continue;
        }
        final w = bulletNext && cur.isEmpty
            ? TextBox('•${w0.text}', w0.left, w0.top, w0.right, w0.bottom)
            : w0;
        bulletNext = false;
        final h = cur.isEmpty ? w.height : min(w.height, cur.last.height);
        final gap = cur.isEmpty ? 0.0 : w.left - cur.last.right;
        // Garis kolom di celah + celah lebih lebar dari spasi biasa =
        // teks kotak sebelah.
        var boundary = false;
        for (var k = 1; k < 7 && cur.isNotEmpty; k++) {
          final x = gridLeft + k * colWidth;
          if (x >= cur.last.right - h * 0.1 && x <= w.left + h * 0.1) {
            boundary = true;
          }
        }
        if (cur.isNotEmpty && (gap > h * 1.2 || (boundary && gap > h * 0.5))) {
          pieces.add(_Piece(cur));
          cur = [];
        }
        cur.add(w);
      }
      if (cur.isNotEmpty) pieces.add(_Piece(cur));
    }
    // Kolom yang dicakup tiap potongan (tulisan melebar = beberapa hari).
    for (final p in pieces) {
      final cols = <int>[];
      for (var k = 0; k < 7; k++) {
        final l = gridLeft + k * colWidth;
        final r = l + colWidth;
        final overlap = min(p.right, r) - max(p.left, l);
        if (overlap > colWidth * 0.25 || columnAt(p.centerX) == k) cols.add(k);
      }
      p.firstCol = cols.reduce(min);
      p.lastCol = cols.reduce(max);
    }
    pieces.sort((a, b) => a.top.compareTo(b.top));
    // Potongan yang bertumpuk rapat dan kolomnya beririsan = satu kegiatan.
    final blocks = <_Piece>[];
    for (final p in pieces) {
      _Piece? into;
      for (final blk in blocks.reversed) {
        final overlapCols =
            p.firstCol <= blk.lastCol && p.lastCol >= blk.firstCol;
        final sameCols = p.firstCol == blk.firstCol && p.lastCol == blk.lastCol;
        // Baris lanjutan: rata tengah atau rata kiri dengan baris di atasnya.
        final aligned =
            (p.centerX - blk.lastCenterX).abs() < colWidth * 0.25 ||
            (p.left - blk.lastLeft).abs() < colWidth * 0.15;
        final gap = p.top - blk.bottom;
        final h = min(p.height, blk.lastLineHeight);
        if (!p.bullet &&
            overlapCols &&
            (sameCols || aligned) &&
            gap < h * 1.0) {
          into = blk;
          break;
        }
      }
      if (into == null) {
        blocks.add(p);
      } else {
        into.absorb(p);
      }
    }
    for (final blk in blocks) {
      final days = <int>[];
      for (var k = blk.firstCol; k <= blk.lastCol; k++) {
        final ds = cellDays[(b, k)];
        if (ds == null) continue;
        if (ds.length == 1) {
          days.add(ds.single);
        } else {
          // Kotak bersama (23/30): pilih tanggal yang angkanya terdekat.
          int pick = ds.first;
          var best = double.infinity;
          for (final e in dayWord.entries) {
            if (!ds.contains(e.value)) continue;
            final dist = (e.key.centerY - blk.centerY).abs();
            if (dist < best) {
              best = dist;
              pick = e.value;
            }
          }
          days.add(pick);
        }
      }
      if (days.isEmpty) continue;
      days.sort();
      var text = cleanCalendarText(_dedupeWords(blk.text));
      final time = _timeIn(text);
      if (time != null) {
        text = cleanCalendarText(text.replaceFirst(time.$1, ''));
      }
      if (text.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').length < 2) continue;
      final dates = [for (final d in days) dateOf(d)];
      entries.add(
        CalendarEntry(
          title: text,
          dates: dates,
          location: dates.length == 1
              ? '$name!${calendarDateLabel(dates.first)}'
              : '$name!${calendarDateLabel(dates.first)}–'
                    '${calendarDateLabel(dates.last)}',
          time: time?.$2,
          spanGuessed: dates.length > 1,
        ),
      );
    }
  }

  // 5. Daftar di samping/bawah kalender.
  entries.addAll(_sideLists(outside, name: name, year: year, month: month));
  entries.sort((a, b) {
    final c = a.dates.first.compareTo(b.dates.first);
    if (c != 0) return c;
    return (a.fromList ? 1 : 0) - (b.fromList ? 1 : 0);
  });
  return MonthCalendarPage(
    name: name,
    year: year,
    month: month,
    entries: entries,
    cells: cells,
    yearGuessed: yearGuessed,
  );
}

/// "FSOG FSOG PUNCAK" → "FSOG PUNCAK" (teks ganda/bayangan di PDF).
String _dedupeWords(String s) {
  final words = s.split(RegExp(r'\s+'));
  // Frasa yang langsung terulang ("LIBUR RAMADHAN LIBUR RAMADHAN").
  for (var n = 1; n <= 6; n++) {
    var i = 0;
    while (i + 2 * n <= words.length) {
      var same = true;
      for (var k = 0; k < n && same; k++) {
        same = words[i + k] == words[i + n + k];
      }
      if (same) {
        words.removeRange(i + n, i + 2 * n);
      } else {
        i++;
      }
    }
  }
  return words.join(' ');
}

/// Jam di dalam teks kotak, mis. "SKL BIPEND 08.00-10.00".
(String, ((int, int), (int, int)?))? _timeIn(String text) {
  final m = RegExp(
    r'\b(\d{1,2}[.:]\d{2})(\s*(?:-|–|—|s/d|sd)\s*(\d{1,2}[.:]\d{2}))?\b',
  ).firstMatch(text);
  if (m == null) return null;
  final range = parseTimeRange(m[0]!);
  if (range == null) return null;
  return (m[0]!, range);
}

class _Piece {
  _Piece(List<TextBox> words)
    : lines = [words],
      left = words.map((w) => w.left).reduce(min),
      right = words.map((w) => w.right).reduce(max),
      top = words.map((w) => w.top).reduce(min),
      bottom = words.map((w) => w.bottom).reduce(max);

  final List<List<TextBox>> lines;
  double left;
  double right;
  double top;
  double bottom;
  int firstCol = 0;
  int lastCol = 0;

  double get height => lines.first.map((w) => w.height).reduce(max);
  double get lastLineHeight => lines.last.map((w) => w.height).reduce(max);
  double get lastLeft => lines.last.map((w) => w.left).reduce(min);
  double get lastCenterX =>
      (lastLeft + lines.last.map((w) => w.right).reduce(max)) / 2;
  double get centerX => (left + right) / 2;
  double get centerY => (top + bottom) / 2;
  bool get bullet => RegExp(r'^[•·▪]').hasMatch(lines.first.first.text);
  String get text => lines.map(_lineText).join(' ');

  void absorb(_Piece p) {
    lines.addAll(p.lines);
    left = min(left, p.left);
    right = max(right, p.right);
    top = min(top, p.top);
    bottom = max(bottom, p.bottom);
    firstCol = min(firstCol, p.firstCol);
    lastCol = max(lastCol, p.lastCol);
  }
}

/// Daftar seperti "LATIHAN HAFLAH: 1. SENIN 12 JAN" atau "RAPAT EVENT:
/// 6: Haflah". Judul daftar diambil dari baris tanpa angka di atasnya.
List<CalendarEntry> _sideLists(
  List<TextBox> words, {
  required String name,
  required int year,
  required int month,
}) {
  final out = <CalendarEntry>[];
  final withDate = RegExp(
    r'^\d{1,2}\s*[.)]\s*(?:[A-Za-z’]+\s*,?\s+)?(\d{1,2})\s+([A-Za-z]{3,})\.?(?:\s+(\d{4}))?\s*(.*)$',
  );
  final dayOnly = RegExp(
    r'^(\d{1,2})(?:\s*[-–]\s*(\d{1,2}))?(?:\s*[:.)]\s*|\s+(?=[A-Za-z]))(.*)$',
  );
  var heading = '';
  // Item "6:" yang judulnya ada di baris berikutnya.
  List<DateTime>? pendingDates;
  final pendingText = <String>[];
  void flushPending() {
    final ds = pendingDates;
    if (ds != null) {
      final text = cleanCalendarText(pendingText.join(' '));
      out.add(_listEntry(name, heading, text, ds));
    }
    pendingDates = null;
    pendingText.clear();
  }

  DateTime yearFor(int m, int d, int? y) {
    if (y != null) return DateTime(y, m, d);
    // Daftar di Desember yang menyebut Januari = tahun berikutnya.
    var yy = year;
    if (m - month > 6) yy--;
    if (month - m > 6) yy++;
    return DateTime(yy, m, d);
  }

  final lines = [
    for (final l in _lines(words))
      if (cleanCalendarText(_lineText(l)).isNotEmpty) l,
  ];
  double bottomOf(List<TextBox> l) => l.map((w) => w.bottom).reduce(max);
  double heightOf(List<TextBox> l) => _median(l.map((w) => w.height).toList());
  // Jarak baris (alas ke alas) dibagi tinggi huruf; nilai yang jauh di atas
  // kebiasaan halaman ini = bagian baru (judul daftar berikutnya). Rasio ini
  // tidak bergantung pada ukuran huruf atau cara pembaca PDF mengukur kotak.
  double ratio(int i) =>
      (bottomOf(lines[i]) - bottomOf(lines[i - 1])) /
      max(heightOf(lines[i]), heightOf(lines[i - 1]));
  final usualRatio = _median([for (var i = 1; i < lines.length; i++) ratio(i)]);
  for (var li = 0; li < lines.length; li++) {
    final l = lines[li];
    final text = cleanCalendarText(_lineText(l));
    if (pendingDates != null && li > 0 && ratio(li) > usualRatio * 1.3) {
      flushPending();
    }
    // Judul daftar ditulis renggang ("R A P A T  E V E N T"): mulai daftar
    // baru walau butir sebelumnya masih menunggu teks.
    final spacedOut =
        l.length >= 4 &&
        l.where((w) => w.text.length == 1).length >= l.length * 0.8;
    if (spacedOut && !RegExp(r'\d').hasMatch(text)) {
      flushPending();
      heading = text;
      continue;
    }
    final a = withDate.firstMatch(text);
    final mon = a == null ? null : _monthShort[_letters(a[2]!).substring(0, 3)];
    if (a != null && mon != null) {
      flushPending();
      final d = int.parse(a[1]!);
      if (d >= 1 && d <= 31) {
        final date = yearFor(mon, d, a[3] == null ? null : int.parse(a[3]!));
        out.add(
          _listEntry(name, heading, cleanCalendarText(a[4] ?? ''), [date]),
        );
      }
      continue;
    }
    final b = dayOnly.firstMatch(text);
    if (b != null) {
      flushPending();
      final last = DateTime(year, month + 1, 0).day;
      final d0 = int.parse(b[1]!);
      final d1 = b[2] == null ? d0 : int.parse(b[2]!);
      if (d0 >= 1 && d1 >= d0 && d1 <= last && d1 - d0 < 7) {
        pendingDates = [
          for (var d = d0; d <= d1; d++) DateTime(year, month, d),
        ];
        if (b[3]!.trim().isNotEmpty) pendingText.add(b[3]!);
      }
      continue;
    }
    if (pendingDates != null) {
      pendingText.add(text);
      continue;
    }
    // Baris tanpa nomor: judul daftar (bukan judul bulan/tahun).
    final letters = _letters(text);
    if (letters.isNotEmpty &&
        !_monthNames.containsKey(letters) &&
        !RegExp(r'^\d+$').hasMatch(text) &&
        text.length <= 48) {
      heading = text;
    }
  }
  flushPending();
  return out;
}

CalendarEntry _listEntry(
  String name,
  String heading,
  String text,
  List<DateTime> dates,
) {
  // Judul daftar umum ("NOTE", "CATATAN") tidak ikut jadi judul kegiatan.
  final generic = RegExp(
    r'^(NOTES?|CATATAN|KETERANGAN|KET)\.?$',
    caseSensitive: false,
  ).hasMatch(heading);
  final title = text.isEmpty
      ? (heading.isEmpty ? '(tanpa judul)' : heading)
      : (heading.isEmpty || generic ? text : '$heading: $text');
  return CalendarEntry(
    title: title,
    dates: dates,
    location: dates.length == 1
        ? '$name!daftar ${calendarDateLabel(dates.first)}'
        : '$name!daftar ${calendarDateLabel(dates.first)}–'
              '${calendarDateLabel(dates.last)}',
    fromList: true,
    listHeading: heading,
  );
}

/// Warna latar kotak tanggal yang bermakna.
enum CellColor {
  /// Merah: libur.
  red,

  /// Kuning/oranye: sorotan kegiatan (sering melebar beberapa hari).
  yellow,
}

/// Golongan warna satu piksel; null = putih/abu/lainnya.
CellColor? classifyCellColor(int r, int g, int b) {
  if (r > 170 && g < 120 && b < 120) return CellColor.red;
  if (r > 200 && g > 150 && b < 140 && r - b > 90) return CellColor.yellow;
  return null;
}
