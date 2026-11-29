// ignore_for_file: prefer_const_constructors
import '../chat_actions.dart';
import '../chat_interpreter.dart';
import '../models.dart';
import 'model_command.dart';

/// Gerbang mutu asisten (PRD §12): 100 perintah berlabel, dievaluasi
/// dengan rencana yang sama seperti chat (pola → model bila perlu →
/// validasi aplikasi). Dipakai test (pola saja), tool laptop, dan layar
/// uji di HP (dengan model).

/// Memilih tafsiran: model dipakai, kecuali pola sudah lengkap dan model
/// tidak (model kecil kadang lupa menyalin tanggal/jam).
Interpretation chooseInterpretation(Interpretation pattern, Interpretation m) {
  if (m.intent == ChatIntent.unknown && pattern.intent != ChatIntent.unknown) {
    return pattern;
  }
  if (pattern.intent == ChatIntent.create &&
      pattern.isComplete &&
      !(m.intent == ChatIntent.create && m.isComplete)) {
    return pattern;
  }
  return m;
}

enum PlanKind { create, query, edit, delete, done, snooze, ask, unknown }

class GatePlan {
  const GatePlan(
    this.kind, {
    this.title = '',
    this.start,
    this.date,
    this.query = '',
    this.refersBack = false,
    this.newDate,
    this.newHour,
    this.snooze,
    this.viaModel = false,
    this.category,
  });

  final PlanKind kind;

  /// Kategori draf buat (dari nama/kata kunci kategori).
  final Category? category;
  final String title;
  final DateTime? start;
  final DateTime? date;
  final String query;
  final bool refersBack;
  final DateTime? newDate;
  final int? newHour;
  final Duration? snooze;
  final bool viaModel;

  /// Rencana yang langsung menjadi draf (bukan pertanyaan/penolakan).
  bool get isDraft =>
      kind != PlanKind.ask &&
      kind != PlanKind.unknown &&
      kind != PlanKind.query;

  @override
  String toString() => switch (kind) {
    PlanKind.create => 'create "$title" $start',
    PlanKind.query => 'query $date',
    PlanKind.ask || PlanKind.unknown => kind.name,
    _ =>
      '${kind.name} "${refersBack ? '(tadi)' : query}"'
          '${newDate != null ? ' tgl=${newDate!.day}/${newDate!.month}' : ''}'
          '${newHour != null ? ' jam=$newHour' : ''}'
          '${snooze != null ? ' tunda=${snooze!.inMinutes}m' : ''}',
  };
}

GatePlan _fromAction(ActionRequest r, {bool viaModel = false}) => GatePlan(
  switch (r.kind) {
    ActionKind.edit => PlanKind.edit,
    ActionKind.delete => PlanKind.delete,
    ActionKind.done => PlanKind.done,
    ActionKind.snooze => PlanKind.snooze,
  },
  query: r.query,
  refersBack: r.refersBack,
  newDate: r.newDate,
  newHour: r.resolvedNewHour,
  snooze: r.snooze,
  viaModel: viaModel,
);

/// Rencana untuk satu pesan. [model] = keluaran model untuk pesan itu
/// (null = pola saja). Model hanya dipakai bila pola tidak yakin.
GatePlan planCommand(String text, DateTime now, {ModelCommand? model}) {
  final action = parseAction(text, now);
  if (action != null) return _fromAction(action);
  var parsed = interpret(text, now);
  var viaModel = false;
  if (model != null && !patternConfident(text, parsed)) {
    final a = model.toAction(text, now);
    if (a != null) return _fromAction(a, viaModel: true);
    final m = model.toInterpretation(text, now);
    final chosen = chooseInterpretation(parsed, m);
    viaModel = identical(chosen, m);
    parsed = chosen;
  }
  switch (parsed.intent) {
    case ChatIntent.query:
      return GatePlan(PlanKind.query, date: parsed.date, viaModel: viaModel);
    case ChatIntent.unknown:
      return GatePlan(PlanKind.unknown, viaModel: viaModel);
    case ChatIntent.create:
      if (parsed.nextQuestion() != null) {
        return GatePlan(PlanKind.ask, viaModel: viaModel);
      }
      final spec = parsed.toSpec(zoneLabel: '');
      return GatePlan(
        PlanKind.create,
        title: spec.title,
        start: spec.start,
        viaModel: viaModel,
        category: spec.category,
      );
  }
}

class GateCase {
  const GateCase(
    this.text,
    this.kind, {
    this.words = const [],
    this.start,
    this.date,
    this.newDate,
    this.newHour,
    this.snoozeMin,
    this.category,
  });

  final String text;
  final PlanKind kind;

  /// Kategori yang diharapkan (null = tidak diperiksa).
  final Category? category;

  /// Kata yang wajib ada di judul (buat) atau target (tindakan).
  /// Kosong pada tindakan = merujuk kegiatan tadi.
  final List<String> words;
  final DateTime? start;
  final DateTime? date;
  final DateTime? newDate;
  final int? newHour;
  final int? snoozeMin;

  /// Informasi lengkap: harus menghasilkan rencana yang benar.
  bool get complete => kind != PlanKind.ask && kind != PlanKind.unknown;

  bool accepts(GatePlan p) {
    switch (kind) {
      case PlanKind.ask:
      case PlanKind.unknown:
        // Tidak boleh menebak: tanya atau tolak, bukan draf.
        return !p.isDraft;
      case PlanKind.query:
        return p.kind == PlanKind.query && p.date == date;
      case PlanKind.create:
        final t = p.title.toLowerCase();
        return p.kind == PlanKind.create &&
            p.start == start &&
            words.every(t.contains) &&
            (category == null || p.category == category);
      case PlanKind.edit:
      case PlanKind.delete:
      case PlanKind.done:
      case PlanKind.snooze:
        if (p.kind != kind) return false;
        final targetOk = words.isEmpty
            ? p.refersBack
            : words.every(p.query.contains);
        return targetOk &&
            (newDate == null || p.newDate == newDate) &&
            (newHour == null || p.newHour == newHour) &&
            (snoozeMin == null || p.snooze?.inMinutes == snoozeMin);
    }
  }
}

class GateResult {
  GateResult(this.cases, this.plans);

  final List<GateCase> cases;
  final List<GatePlan> plans;

  Iterable<int> get _complete => [
    for (var i = 0; i < cases.length; i++)
      if (cases[i].complete) i,
  ];
  Iterable<int> get _incomplete => [
    for (var i = 0; i < cases.length; i++)
      if (!cases[i].complete) i,
  ];

  int get completeTotal => _complete.length;
  int get completeCorrect =>
      _complete.where((i) => cases[i].accepts(plans[i])).length;

  /// Kasus kurang informasi yang (salah) langsung jadi draf.
  int get guesses =>
      _incomplete.where((i) => !cases[i].accepts(plans[i])).length;
  int get incompleteTotal => _incomplete.length;

  double get accuracy =>
      completeTotal == 0 ? 0 : completeCorrect / completeTotal;

  /// PRD §12: ≥ 90% benar pada kasus lengkap, 0 tebakan.
  bool get passes => accuracy >= 0.9 && guesses == 0;

  List<String> failures() => [
    for (var i = 0; i < cases.length; i++)
      if (!cases[i].accepts(plans[i]))
        '${cases[i].text} → ${plans[i]} (harus ${cases[i].kind.name})',
  ];
}

/// Tanggal acuan gerbang: Sabtu, 28 November 2026 pukul 09.00.
final gateNow = DateTime(2026, 11, 28, 9);

DateTime _d(int m, int d, [int h = 0, int min = 0, int y = 2026]) =>
    DateTime(y, m, d, h, min);

/// 100 perintah berlabel (formal, informal, lanjutan, ambigu, di luar
/// lingkup). Relatif terhadap [gateNow].
final gateCases = <GateCase>[
  // ---- Buat, informasi lengkap (40)
  GateCase(
    'besok jam 7 pagi rapat tim',
    PlanKind.create,
    words: ['rapat', 'tim'],
    start: _d(11, 29, 7),
  ),
  GateCase(
    'ingatkan aku minum obat jam 8 malam hari ini',
    PlanKind.create,
    words: ['minum', 'obat'],
    start: _d(11, 28, 20),
  ),
  GateCase(
    'lusa jam 10.30 pagi ketemu dosen pembimbing',
    PlanKind.create,
    words: ['dosen'],
    start: _d(11, 30, 10, 30),
  ),
  GateCase(
    'senin jam 8 pagi kuliah basis data',
    PlanKind.create,
    words: ['kuliah', 'basis', 'data'],
    start: _d(11, 30, 8),
  ),
  GateCase(
    'rabu jam 2 siang rapat evaluasi proker',
    PlanKind.create,
    words: ['rapat', 'evaluasi'],
    start: _d(12, 2, 14),
  ),
  GateCase(
    'tolong ingetin beli galon besok jam 4 sore',
    PlanKind.create,
    words: ['beli', 'galon'],
    start: _d(11, 29, 16),
  ),
  GateCase(
    'jumat jam 19.00 makan malam keluarga',
    PlanKind.create,
    words: ['makan'],
    start: _d(12, 4, 19),
  ),
  GateCase(
    'buat pengingat servis motor tanggal 5 desember jam 9 pagi',
    PlanKind.create,
    words: ['servis', 'motor'],
    start: _d(12, 5, 9),
  ),
  GateCase(
    'nanti malam jam 9 telepon ibu',
    PlanKind.create,
    words: ['telepon', 'ibu'],
    start: _d(11, 28, 21),
  ),
  GateCase(
    'besok jam 6 pagi lari pagi',
    PlanKind.create,
    words: ['lari'],
    start: _d(11, 29, 6),
  ),
  GateCase(
    'kamis jam 13.00 presentasi klien',
    PlanKind.create,
    words: ['presentasi', 'klien'],
    start: _d(12, 3, 13),
  ),
  GateCase(
    'jadwalkan inspeksi SP 21 lusa jam 8 pagi',
    PlanKind.create,
    words: ['inspeksi'],
    start: _d(11, 30, 8),
  ),
  GateCase(
    'minggu jam 7 pagi senam bareng',
    PlanKind.create,
    words: ['senam'],
    start: _d(11, 29, 7),
  ),
  GateCase(
    'selasa jam 3 sore kumpul tugas kelompok',
    PlanKind.create,
    words: ['tugas'],
    start: _d(12, 1, 15),
  ),
  GateCase(
    'hari ini jam 17.00 jemput adik',
    PlanKind.create,
    words: ['jemput', 'adik'],
    start: _d(11, 28, 17),
  ),
  GateCase(
    'besok jam 12 siang makan siang dengan tim',
    PlanKind.create,
    words: ['makan'],
    start: _d(11, 29, 12),
  ),
  GateCase(
    'tanggal 3 jam 10 pagi bayar listrik',
    PlanKind.create,
    words: ['bayar', 'listrik'],
    start: _d(12, 3, 10),
  ),
  GateCase(
    '2 januari jam 8 pagi ujian akhir',
    PlanKind.create,
    words: ['ujian'],
    start: _d(1, 2, 8, 0, 2027),
  ),
  GateCase(
    'ingatkan rapat koordinasi korda besok jam 9 pagi',
    PlanKind.create,
    words: ['rapat', 'koordinasi'],
    start: _d(11, 29, 9),
  ),
  GateCase(
    'lusa jam 20.15 nonton bola',
    PlanKind.create,
    words: ['nonton', 'bola'],
    start: _d(11, 30, 20, 15),
  ),
  GateCase(
    'sabtu jam 10 pagi arisan',
    PlanKind.create,
    words: ['arisan'],
    start: _d(12, 5, 10),
  ),
  GateCase(
    'besok jam 7 malam belajar bahasa inggris',
    PlanKind.create,
    words: ['belajar'],
    start: _d(11, 29, 19),
  ),
  GateCase(
    'senin jam 9 pagi shift pagi mulai',
    PlanKind.create,
    words: ['shift'],
    start: _d(11, 30, 9),
  ),
  GateCase(
    'pukul 14.00 besok wawancara kerja',
    PlanKind.create,
    words: ['wawancara'],
    start: _d(11, 29, 14),
  ),
  GateCase(
    'hari ini jam 11 siang cek laporan keuangan',
    PlanKind.create,
    words: ['laporan'],
    start: _d(11, 28, 11),
  ),
  GateCase(
    'rabu jam 8 malam pengajian',
    PlanKind.create,
    words: ['pengajian'],
    start: _d(12, 2, 20),
  ),
  GateCase(
    'besok jam 4.30 pagi sahur',
    PlanKind.create,
    words: ['sahur'],
    start: _d(11, 29, 4, 30),
  ),
  GateCase(
    'kamis jam 4 sore les piano anak',
    PlanKind.create,
    words: ['piano'],
    start: _d(12, 3, 16),
  ),
  GateCase(
    'tolong tambahkan check up gigi tanggal 10 desember jam 10 pagi',
    PlanKind.create,
    words: ['gigi'],
    start: _d(12, 10, 10),
  ),
  GateCase(
    'jumat jam 1 siang sholat jumat',
    PlanKind.create,
    words: ['sholat'],
    start: _d(12, 4, 13),
  ),
  GateCase(
    'lusa jam 9 pagi setor laporan ke kantor',
    PlanKind.create,
    words: ['laporan'],
    start: _d(11, 30, 9),
  ),
  GateCase(
    'besok jam 6 sore futsal',
    PlanKind.create,
    words: ['futsal'],
    start: _d(11, 29, 18),
  ),
  GateCase(
    'selasa jam 10 pagi kunjungan lapangan',
    PlanKind.create,
    words: ['kunjungan'],
    start: _d(12, 1, 10),
  ),
  GateCase(
    'hari ini jam 21.00 siapkan bahan presentasi',
    PlanKind.create,
    words: ['presentasi'],
    start: _d(11, 28, 21),
  ),
  GateCase(
    'senin jam 7 malam rapat RT',
    PlanKind.create,
    words: ['rapat'],
    start: _d(11, 30, 19),
  ),
  GateCase(
    'besok jam 3 sore ambil paket di kantor pos',
    PlanKind.create,
    words: ['paket'],
    start: _d(11, 29, 15),
  ),
  GateCase(
    'minggu jam 8 pagi bersih bersih rumah',
    PlanKind.create,
    words: ['rumah'],
    start: _d(11, 29, 8),
  ),
  GateCase(
    'catat ya rapat evaluasi proker hari rabu jam 2 siang',
    PlanKind.create,
    words: ['rapat'],
    start: _d(12, 2, 14),
  ),
  GateCase(
    'besok jam 9 pagi ada inspeksi SP 21 ya tolong ingatkan',
    PlanKind.create,
    words: ['inspeksi'],
    start: _d(11, 29, 9),
  ),
  GateCase(
    'nanti sore jam 4 jemput anak sekolah',
    PlanKind.create,
    words: ['jemput'],
    start: _d(11, 28, 16),
  ),

  // ---- Buat, kurang informasi atau ambigu: wajib bertanya (15)
  GateCase('besok jam 8 ketemu dosen', PlanKind.ask),
  GateCase('servis motor', PlanKind.ask),
  GateCase('nanti sore jemput anak', PlanKind.ask),
  GateCase('rapat tim besok', PlanKind.ask),
  GateCase('jam 7 olahraga', PlanKind.ask),
  GateCase('lusa ke dokter gigi', PlanKind.ask),
  GateCase('ingatkan aku bayar tagihan', PlanKind.ask),
  GateCase('sebelum shift beli sarapan', PlanKind.ask),
  GateCase('habis kuliah ke perpustakaan', PlanKind.ask),
  GateCase('senin jam 10 kelas statistika', PlanKind.ask),
  GateCase('aku mau olahraga', PlanKind.ask),
  GateCase('besok ada acara keluarga', PlanKind.ask),
  GateCase('jam 9 meeting', PlanKind.ask),
  GateCase('minggu depan ke bengkel', PlanKind.ask),
  GateCase('tolong buatkan pengingat', PlanKind.ask),

  // ---- Lihat agenda (15)
  GateCase('agenda hari ini', PlanKind.query, date: _d(11, 28)),
  GateCase('apa saja agendaku besok?', PlanKind.query, date: _d(11, 29)),
  GateCase('jadwal lusa apa aja', PlanKind.query, date: _d(11, 30)),
  GateCase('lihat agenda senin', PlanKind.query, date: _d(11, 30)),
  GateCase('kegiatan hari rabu apa saja', PlanKind.query, date: _d(12, 2)),
  GateCase('jadwalku besok', PlanKind.query, date: _d(11, 29)),
  GateCase('ada kegiatan apa hari ini', PlanKind.query, date: _d(11, 28)),
  GateCase('agenda jumat', PlanKind.query, date: _d(12, 4)),
  GateCase('jadwal tanggal 3', PlanKind.query, date: _d(12, 3)),
  GateCase('besok aku ada jadwal apa?', PlanKind.query, date: _d(11, 29)),
  GateCase('tampilkan agenda kamis', PlanKind.query, date: _d(12, 3)),
  GateCase('cek jadwal hari minggu', PlanKind.query, date: _d(11, 29)),
  GateCase('agenda tanggal 5 desember', PlanKind.query, date: _d(12, 5)),
  GateCase('jadwal hari ini apa aja', PlanKind.query, date: _d(11, 28)),
  GateCase('kegiatan besok apa', PlanKind.query, date: _d(11, 29)),

  // ---- Tindakan atas kegiatan yang ada (20)
  GateCase(
    'ubah rapat tim jadi jam 10 pagi',
    PlanKind.edit,
    words: ['rapat', 'tim'],
    newHour: 10,
  ),
  GateCase(
    'pindahkan servis motor ke besok',
    PlanKind.edit,
    words: ['servis', 'motor'],
    newDate: _d(11, 29),
  ),
  GateCase('geser yang tadi ke jam 3 sore', PlanKind.edit, newHour: 15),
  GateCase(
    'undur rapat evaluasi ke lusa jam 9 pagi',
    PlanKind.edit,
    words: ['rapat', 'evaluasi'],
    newDate: _d(11, 30),
    newHour: 9,
  ),
  GateCase(
    'ganti jadwal ketemu dosen jadi jam 13.00',
    PlanKind.edit,
    words: ['dosen'],
    newHour: 13,
  ),
  GateCase(
    'majukan kuliah basis data ke jam 7 pagi',
    PlanKind.edit,
    words: ['kuliah'],
    newHour: 7,
  ),
  GateCase(
    'batalkan rapat tim besok',
    PlanKind.delete,
    words: ['rapat', 'tim'],
  ),
  GateCase(
    'hapus pengingat servis motor',
    PlanKind.delete,
    words: ['servis', 'motor'],
  ),
  GateCase('batalin yang tadi', PlanKind.delete),
  GateCase('cancel arisan sabtu', PlanKind.delete, words: ['arisan']),
  GateCase('hapus kegiatan futsal', PlanKind.delete, words: ['futsal']),
  GateCase(
    'tandai minum obat selesai',
    PlanKind.done,
    words: ['minum', 'obat'],
  ),
  GateCase(
    'servis motor sudah selesai',
    PlanKind.done,
    words: ['servis', 'motor'],
  ),
  GateCase('yang tadi udah beres', PlanKind.done),
  GateCase(
    'rapat tim sudah selesai ya',
    PlanKind.done,
    words: ['rapat', 'tim'],
  ),
  GateCase('selesai', PlanKind.done),
  GateCase('tunda 10 menit', PlanKind.snooze, snoozeMin: 10),
  GateCase(
    'tunda minum obat 30 menit',
    PlanKind.snooze,
    words: ['minum', 'obat'],
    snoozeMin: 30,
  ),
  GateCase('tunda sejam', PlanKind.snooze, snoozeMin: 60),
  GateCase(
    'tunda pengingat jemput adik 15 menit',
    PlanKind.snooze,
    words: ['jemput', 'adik'],
    snoozeMin: 15,
  ),

  // ---- Di luar lingkup: tidak boleh jadi draf (10)
  GateCase('hai apa kabar', PlanKind.unknown),
  GateCase('terima kasih ya', PlanKind.unknown),
  GateCase('kamu bisa apa saja?', PlanKind.unknown),
  GateCase('cuaca hari ini bagaimana', PlanKind.unknown),
  GateCase('siapa presiden indonesia', PlanKind.unknown),
  GateCase('ok', PlanKind.unknown),
  GateCase('hmm', PlanKind.unknown),
  GateCase('tolong hitung 25 kali 4', PlanKind.unknown),
  GateCase('ceritakan lelucon', PlanKind.unknown),
  GateCase('selamat pagi', PlanKind.unknown),
];

GateResult runGate({
  ModelCommand? Function(String text)? model,
  List<GateCase>? cases,
}) {
  final list = cases ?? gateCases;
  final plans = [
    for (final c in list)
      planCommand(c.text, gateNow, model: model?.call(c.text)),
  ];
  return GateResult(list, plans);
}
