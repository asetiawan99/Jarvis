import 'dart:convert';

import '../chat_interpreter.dart';
import '../clock.dart';
import '../models.dart';

/// Keluaran terstruktur model lokal (PRD §11). Model hanya MENGUSULKAN;
/// tanggal relatif dihitung aplikasi secara deterministik, dan hasilnya
/// tetap lewat klarifikasi dan draf yang dikonfirmasi pengguna.

const assistantSchema = <String, Object?>{
  'type': 'object',
  'properties': {
    'intent': {
      'type': 'string',
      'enum': ['create', 'query', 'unknown'],
    },
    'title': {'type': 'string', 'maxLength': 80},
    'date': {'type': 'string', 'maxLength': 40},
    'time': {'type': 'string', 'maxLength': 30},
    'category': {
      'type': 'string',
      'enum': ['pribadi', 'kuliah', 'pekerjaan', 'none'],
    },
  },
  'required': ['intent', 'title', 'date', 'time', 'category'],
  'additionalProperties': false,
};

const assistantSystemPrompt = '''
Kamu pengurai perintah untuk aplikasi pengingat berbahasa Indonesia.
Ubah pesan pengguna menjadi JSON. Jangan menjawab dengan kalimat.
- intent: "create" bila pengguna ingin membuat pengingat/kegiatan, "query" bila ingin melihat agenda/jadwal, selain itu "unknown".
- title: nama kegiatan singkat tanpa kata tanggal/jam (kosong bila tidak ada).
- date: SALIN ungkapan tanggal persis seperti ditulis pengguna, mis. "besok", "lusa", "senin", "5 desember" (kosong bila tidak ada). Jangan menghitung tanggal.
- time: SALIN ungkapan jam persis seperti ditulis, mis. "jam 8 malam", "19.30" (kosong bila tidak ada). Jangan menebak pagi/malam.
- category: pribadi, kuliah, pekerjaan, atau none.
Contoh: "besok jam 7 pagi rapat tim" -> {"intent":"create","title":"Rapat tim","date":"besok","time":"jam 7 pagi","category":"pekerjaan"}
Contoh: "apa saja agendaku lusa?" -> {"intent":"query","title":"","date":"lusa","time":"","category":"none"}''';

class ModelCommand {
  const ModelCommand({
    required this.intent,
    this.title = '',
    this.date = '',
    this.time = '',
    this.category,
  });

  final ChatIntent intent;
  final String title;
  final String date;
  final String time;
  final Category? category;

  /// Membaca JSON model. Keluaran yang tidak sah ditolak (bukan ditebak).
  static ModelCommand? parse(String raw) {
    Object? decoded;
    try {
      decoded = jsonDecode(raw.trim());
    } on FormatException {
      return null;
    }
    if (decoded is! Map) return null;
    final j = decoded;
    final intent = switch (j['intent']) {
      'create' => ChatIntent.create,
      'query' => ChatIntent.query,
      'unknown' => ChatIntent.unknown,
      _ => null,
    };
    if (intent == null) return null;
    String str(String k, int max) {
      final v = j[k];
      if (v is! String) return '';
      final t = v.replaceAll(RegExp(r'[\r\n\t]+'), ' ').trim();
      return t.length > max ? t.substring(0, max) : t;
    }

    return ModelCommand(
      intent: intent,
      title: str('title', 80),
      date: str('date', 40),
      time: str('time', 30),
      category: switch (j['category']) {
        'pribadi' => Category.pribadi,
        'kuliah' => Category.kuliah,
        'pekerjaan' => Category.pekerjaan,
        _ => null,
      },
    );
  }

  /// Menjadi [Interpretation] yang sama dengan pengenal pola. Ungkapan
  /// tanggal/jam yang tidak tertulis di pesan pengguna dibuang (model tidak
  /// boleh mengarang waktu); yang tersisa ditanyakan lewat klarifikasi.
  Interpretation toInterpretation(String userText, DateTime now) {
    final date = _grounded(this.date, userText) ? this.date : '';
    var time = _grounded(this.time, userText) ? this.time : '';
    if (time.isNotEmpty &&
        !RegExp(r'\b(jam|pukul)\b', caseSensitive: false).hasMatch(time)) {
      time = 'jam $time';
    }
    final when = interpret('$date $time'.trim(), now);
    if (intent == ChatIntent.query) {
      return Interpretation(
        intent: ChatIntent.query,
        date: when.date ?? dateOnly(now),
      );
    }
    if (intent != ChatIntent.create) {
      return const Interpretation(intent: ChatIntent.unknown);
    }
    // Judul: kata tanggal/jam dibuang; kata yang tidak ada di pesan pengguna
    // berarti dikarang → pakai judul dari pengenal pola.
    final pattern = interpret(userText, now);
    var t = interpret(title.trim(), now).title ?? '';
    if (t.isEmpty || !_grounded(t, userText)) t = pattern.title ?? '';
    return Interpretation(
      intent: ChatIntent.create,
      title: t.isEmpty ? null : t[0].toUpperCase() + t.substring(1),
      date: date.isEmpty ? null : when.date,
      hour: time.isEmpty ? null : when.hour,
      minute: time.isEmpty ? 0 : when.minute,
      period: time.isEmpty ? null : when.period,
      // Kategori dari kata kunci (model kecil sering asal menebak).
      category: pattern.category,
    );
  }

  static final _filler = RegExp(
    r'\b(jam|pukul|tanggal|tgl|pada|hari|nanti)\b',
    caseSensitive: false,
  );

  /// Setiap kata/angka ungkapan harus ada di pesan pengguna.
  static bool _grounded(String expr, String userText) {
    final e = expr.toLowerCase().replaceAll(_filler, ' ');
    final words = RegExp(r"[a-z0-9']+").allMatches(e).map((m) => m[0]!);
    if (words.isEmpty) return false;
    final u = userText.toLowerCase();
    for (final w in words) {
      if (RegExp(r'^\d+$').hasMatch(w)) {
        // Angka: harus muncul sebagai angka utuh ("8" cocok "jam 8", "08.00").
        final n = int.parse(w);
        final found = RegExp(r'\d+').allMatches(u).any((m) {
          return int.parse(m[0]!) == n;
        });
        if (!found) return false;
      } else if (!RegExp('\\b${RegExp.escape(w)}').hasMatch(u)) {
        return false;
      }
    }
    return true;
  }
}
