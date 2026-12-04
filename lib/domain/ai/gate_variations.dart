import 'dart:math';

import '../models.dart';
import 'assistant_gate.dart';

/// Variasi sistematis untuk gerbang asisten (permintaan pemilik produk
/// 30 Nov 2026: dari 100 menjadi ±1000 perintah). Kasus dibentuk dari
/// kombinasi kegiatan × tanggal × jam × gaya kalimat, dengan jawaban yang
/// dihitung generator (bukan dari pengenal pola), lalu diambil secara
/// deterministik agar hasilnya sama setiap kali dijalankan.
///
/// Catatan jujur: variasi ini disusun oleh pembuat pengenal pola, jadi
/// bukan uji independen. Kalimat asli pengguna dimasukkan sebagai
/// kelompok tersendiri saat tersedia.
List<GateCase> generatedGateCases({int seed = 20261130}) {
  final rnd = Random(seed);
  T pick<T>(List<T> xs) => xs[rnd.nextInt(xs.length)];
  final cases = <GateCase>[];

  // ---- Buat, informasi lengkap (600)
  for (var i = 0; cases.length < 600 && i < 20000; i++) {
    final act = pick(_activities);
    final date = pick(_dates);
    final time = pick(_times);
    // "hari ini" sebelum 09.00 (jam acuan) sudah lewat: lewati.
    if (date.offsetDays == 0 && date.fixed == null && time.hour < 10) continue;
    final style = pick(_createStyles);
    final text = style(act.phrase, date.phrase, time.phrase);
    if (cases.any((c) => c.text == text)) continue;
    final day = date.resolve();
    cases.add(
      GateCase(
        text,
        PlanKind.create,
        words: act.words,
        start: DateTime(day.year, day.month, day.day, time.hour, time.minute),
        category: act.category,
      ),
    );
  }

  // ---- Kurang informasi: wajib bertanya, tidak menebak (150)
  final asks = <GateCase>[];
  for (var i = 0; asks.length < 150 && i < 20000; i++) {
    final act = pick(_activities);
    final text = switch (rnd.nextInt(4)) {
      // Tanpa jam.
      0 => '${pick(_dates).phrase} ${act.phrase}',
      1 => '${act.phrase} ${pick(_dates).phrase}',
      // Jam tanpa pagi/siang/malam (1–11) → "pagi atau malam?".
      2 => '${pick(_dates).phrase} jam ${1 + rnd.nextInt(11)} ${act.phrase}',
      // Tanpa tanggal dan jam.
      _ => 'ingatkan ${act.phrase}',
    };
    if (asks.any((c) => c.text == text)) continue;
    asks.add(GateCase(text, PlanKind.ask));
  }
  cases.addAll(asks);

  // ---- Lihat agenda (100)
  final queries = <GateCase>[];
  for (var i = 0; queries.length < 100 && i < 20000; i++) {
    final date = pick(_dates);
    final text = pick(_queryStyles)(date.phrase);
    if (queries.any((c) => c.text == text)) continue;
    queries.add(GateCase(text, PlanKind.query, date: date.resolve()));
  }
  cases.addAll(queries);

  // ---- Tindakan atas kegiatan yang ada (80)
  final actions = <GateCase>[];
  for (var i = 0; actions.length < 80 && i < 20000; i++) {
    final act = pick(_activities);
    final GateCase c;
    switch (rnd.nextInt(4)) {
      case 0:
        final verb = pick(['batalkan', 'hapus', 'batalin', 'cancel']);
        c = GateCase(
          '$verb ${act.phrase}',
          PlanKind.delete,
          words: act.targetWords,
        );
      case 1:
        final tail = pick(['sudah selesai', 'udah beres', 'sudah selesai ya']);
        c = GateCase(
          '${act.phrase} $tail',
          PlanKind.done,
          words: act.targetWords,
        );
      case 2:
        final m = pick([10, 15, 30]);
        c = GateCase(
          'tunda ${act.phrase} $m menit',
          PlanKind.snooze,
          words: act.targetWords,
          snoozeMin: m,
        );
      default:
        final t = pick(_times.where((t) => t.minute == 0).toList());
        final verb = pick(['ubah', 'pindahkan', 'geser']);
        c = GateCase(
          '$verb ${act.phrase} jadi ${t.phrase}',
          PlanKind.edit,
          words: act.targetWords,
          newHour: t.hour,
        );
    }
    if (actions.any((x) => x.text == c.text)) continue;
    actions.add(c);
  }
  cases.addAll(actions);

  // ---- Di luar lingkup (20)
  cases.addAll([for (final t in _outOfScope) GateCase(t, PlanKind.unknown)]);
  return cases;
}

class _Activity {
  const _Activity(this.phrase, this.words, this.category, [this.target]);

  final String phrase;

  /// Kata yang wajib ada di judul.
  final List<String> words;
  final Category category;

  /// Kata target untuk tindakan (bawaan = [words]).
  final List<String>? target;

  List<String> get targetWords => target ?? words;
}

const _activities = [
  _Activity('rapat koordinasi bulanan', [
    'koordinasi',
  ], Category.rapatKoordinasi),
  _Activity('rakor mingguan', ['rakor'], Category.rapatKoordinasi),
  _Activity('rapat TU', ['rapat', 'tu'], Category.rapatTuTps),
  _Activity('rapat TPS kecamatan', ['tps'], Category.rapatTuTps),
  _Activity('rapat panitia event', ['panitia'], Category.rapatEvent),
  // "acara" dibuang dari target tindakan (kata umum); cukup "briefing".
  _Activity(
    'briefing acara jalan sehat',
    ['acara'],
    Category.rapatEvent,
    ['briefing'],
  ),
  _Activity('agenda yayasan', ['yayasan'], Category.agendaYayasan),
  _Activity('rapat pengurus yayasan', ['yayasan'], Category.agendaYayasan),
  _Activity('setor tabungan ke bank', ['setor'], Category.bank),
  _Activity('bayar cicilan motor', ['cicilan'], Category.bank),
  _Activity('kumpul komunitas', ['komunitas'], Category.organisasi),
  _Activity('rapat organisasi pemuda', ['organisasi'], Category.organisasi),
  _Activity('kuliah basis data', ['kuliah'], Category.kuliah),
  _Activity('ketemu dosen pembimbing', ['dosen'], Category.kuliah),
  _Activity('inspeksi gudang', ['inspeksi'], Category.pekerjaan),
  _Activity('rapat tim', ['rapat', 'tim'], Category.pekerjaan),
  _Activity('minum obat', ['obat'], Category.pribadi),
  _Activity('jemput anak', ['jemput'], Category.pribadi),
  _Activity('servis motor', ['servis'], Category.pribadi),
];

class _DatePhrase {
  const _DatePhrase(this.phrase, this.offsetDays, [this.fixed]);

  final String phrase;
  final int offsetDays;
  final DateTime? fixed;

  DateTime resolve() =>
      fixed ?? DateTime(gateNow.year, gateNow.month, gateNow.day + offsetDays);
}

/// Relatif terhadap Sabtu, 28 November 2026.
final _dates = [
  const _DatePhrase('besok', 1),
  const _DatePhrase('bsk', 1),
  const _DatePhrase('lusa', 2),
  const _DatePhrase('hari ini', 0),
  const _DatePhrase('senin', 2),
  const _DatePhrase('selasa', 3),
  const _DatePhrase('rabu', 4),
  const _DatePhrase('kamis', 5),
  const _DatePhrase('jumat', 6),
  const _DatePhrase('minggu', 1),
  _DatePhrase('tanggal 5', 0, DateTime(2026, 12, 5)),
  _DatePhrase('tgl 10', 0, DateTime(2026, 12, 10)),
  _DatePhrase('5 desember', 0, DateTime(2026, 12, 5)),
  _DatePhrase('12 des', 0, DateTime(2026, 12, 12)),
  _DatePhrase('3 januari', 0, DateTime(2027, 1, 3)),
];

class _TimePhrase {
  const _TimePhrase(this.phrase, this.hour, [this.minute = 0]);

  final String phrase;
  final int hour;
  final int minute;
}

const _times = [
  _TimePhrase('jam 7 pagi', 7),
  _TimePhrase('jm 8 pagi', 8),
  _TimePhrase('jam 10 pagi', 10),
  _TimePhrase('jam 10.30', 10, 30),
  _TimePhrase('jam 13.00', 13),
  _TimePhrase('jam 2 siang', 14),
  _TimePhrase('pukul 14.30', 14, 30),
  _TimePhrase('jam 4 sore', 16),
  _TimePhrase('jam 19:00', 19),
  _TimePhrase('jam 8 malam', 20),
  _TimePhrase('pkl 09.00', 9),
  _TimePhrase('jam 07.30', 7, 30),
];

typedef _Style = String Function(String act, String date, String time);

final List<_Style> _createStyles = [
  (a, d, t) => '$d $t $a',
  (a, d, t) => '$a $d $t',
  (a, d, t) => 'ingatkan $a $d $t',
  (a, d, t) => 'tolong ingetin $a $t $d',
  (a, d, t) => 'buat pengingat $a $d $t',
  (a, d, t) => '$d ada $a $t ya',
  (a, d, t) => 'Mohon diingatkan $a $d $t',
  (a, d, t) => '$t $d $a',
];

final List<String Function(String date)> _queryStyles = [
  (d) => 'agenda $d',
  (d) => 'apa saja agendaku $d?',
  (d) => 'jadwal $d apa aja',
  (d) => 'lihat agenda $d',
  (d) => 'kegiatan $d apa saja',
  (d) => 'jadwalku $d',
  (d) => 'ada kegiatan apa $d',
];

const _outOfScope = [
  'halo',
  'makasih banyak',
  'kamu siapa',
  'bagaimana cuaca besok',
  'berita hari ini apa',
  'oke siap',
  'wkwk',
  'tolong terjemahkan ke inggris',
  'berapa 12 tambah 30',
  'nyanyikan lagu',
  'selamat malam',
  'lagi apa',
  'sip',
  'boleh minta resep nasi goreng',
  'kenapa langit biru',
  'apa itu inflasi',
  'buka youtube',
  'kirim pesan ke budi',
  'putar musik',
  'hmm oke',
];

/// Gerbang lengkap: 100 kasus asli + variasi (tanpa kalimat kembar).
final List<GateCase> allGateCases = () {
  final seen = {for (final c in gateCases) c.text};
  return [
    ...gateCases,
    for (final c in generatedGateCases())
      if (seen.add(c.text)) c,
  ];
}();

/// Contoh acak tetap (untuk panel uji di HP agar waktunya wajar).
List<GateCase> sampleGateCases(int count, {int seed = 7}) {
  final list = [...allGateCases]..shuffle(Random(seed));
  return list.take(count).toList();
}
