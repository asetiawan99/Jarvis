import 'package:jarvis/domain/import/layout_table.dart';

/// Kalender bulanan buatan (fiktif) dalam bentuk kata berposisi, meniru
/// kalender pendidikan: judul huruf renggang, baris nama hari, angka tanggal
/// di pojok kanan atas kotak, kegiatan di tengah kotak, daftar di samping.
class CalendarWordsBuilder {
  CalendarWordsBuilder({
    required this.year,
    required this.month,
    this.sundayFirst = true,
  });

  final int year;
  final int month;
  final bool sundayFirst;

  static const double left = 40;
  static const double colWidth = 100;
  static const double headerTop = 120;
  static const double rowTop0 = 140;
  static const double rowHeight = 90;
  static const double sideLeft = 760;

  final words = <TextBox>[];

  static const _monthNames = [
    'JANUARI',
    'FEBRUARI',
    'MARET',
    'APRIL',
    'MEI',
    'JUNI',
    'JULI',
    'AGUSTUS',
    'SEPTEMBER',
    'OKTOBER',
    'NOVEMBER',
    'DESEMBER',
  ];

  int get firstCol {
    final wd = DateTime(year, month).weekday; // 1 = Senin
    return sundayFirst ? wd % 7 : wd - 1;
  }

  int colOf(int day) => (firstCol + day - 1) % 7;
  int rowOf(int day) => (firstCol + day - 1) ~/ 7;

  /// Huruf renggang: satu kata per huruf (seperti PDF Canva).
  void spaced(String text, double x, double top, double h) {
    var cx = x;
    for (final ch in text.split('')) {
      if (ch == ' ') {
        cx += h * 0.9;
        continue;
      }
      words.add(TextBox(ch, cx, top, cx + h * 0.6, top + h));
      cx += h * 0.6 + h * 0.3;
    }
  }

  /// Kata-kata biasa satu baris mulai [x].
  void line(String text, double x, double top, double h) {
    var cx = x;
    for (final w in text.split(' ')) {
      final width = w.length * h * 0.6;
      words.add(TextBox(w, cx, top, cx + width, top + h));
      cx += width + h * 0.3;
    }
  }

  double lineWidth(String text, double h) =>
      text.length * h * 0.6 - text.split(' ').length * h * 0.3 + h * 0.3;

  void build() {
    spaced(_monthNames[month - 1], 300, 30, 30);
    line('$year', 420, 70, 24);
    final days = sundayFirst
        ? ['MINGGU', 'SENIN', 'SELASA', 'RABU', 'KAMIS', 'JUM’AT', 'SABTU']
        : ['SENIN', 'SELASA', 'RABU', 'KAMIS', 'JUM’AT', 'SABTU', 'MINGGU'];
    for (var k = 0; k < 7; k++) {
      const h = 8.0;
      final w = days[k].length * h * 0.9;
      spaced(days[k], left + k * colWidth + (colWidth - w) / 2, headerTop, h);
    }
    final last = DateTime(year, month + 1, 0).day;
    final rows = rowOf(last) + 1;
    for (var d = 1; d <= last; d++) {
      var r = rowOf(d);
      final c = colOf(d);
      var top = rowTop0 + r * rowHeight + 4;
      var x = left + (c + 1) * colWidth - 4 - '$d'.length * 8;
      if (rows == 6 && r == 5) {
        // Kotak bersama: angka di pojok kiri bawah kotak baris ke-5.
        r = 4;
        top = rowTop0 + r * rowHeight + rowHeight * 0.75;
        x = left + c * colWidth + 4;
      }
      words.add(TextBox('$d', x, top, x + '$d'.length * 8, top + 14));
    }
  }

  /// Kegiatan di kotak tanggal [day] (beberapa baris, rata tengah).
  void cell(int day, List<String> lines, {double h = 11, double dy = 26}) {
    final c = colOf(day);
    final r = rowOf(day);
    for (var i = 0; i < lines.length; i++) {
      final w = lineWidth(lines[i], h);
      line(
        lines[i],
        left + c * colWidth + (colWidth - w) / 2,
        rowTop0 + r * rowHeight + dy + i * h * 1.2,
        h,
      );
    }
  }

  /// Tulisan yang melebar dari kotak [from] sampai [to] (satu baris).
  void span(int from, int to, String text, {double h = 16}) {
    final c0 = colOf(from);
    final c1 = colOf(to);
    final r = rowOf(from);
    final w = lineWidth(text, h);
    final mid = left + (c0 + c1 + 1) * colWidth / 2;
    line(text, mid - w / 2, rowTop0 + r * rowHeight + 40, h);
  }

  /// Daftar di samping kalender.
  double _sideTop = 150;
  void sideHeading(String text) {
    // Judul daftar diberi jarak lebih di atasnya.
    _sideTop += 12;
    spaced(text, sideLeft, _sideTop, 8);
    _sideTop += 20;
  }

  void sideLine(String text) {
    // Baris daftar rapat seperti di PDF (kotak baris saling menempel).
    line(text, sideLeft + 10, _sideTop, 14);
    _sideTop += 15;
  }
}
