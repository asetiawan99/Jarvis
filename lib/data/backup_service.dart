import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:sqflite/sqflite.dart';

import '../app/app_info.dart';
import '../app/backup_port.dart';
import '../domain/clock.dart';
import 'db/agenda_database.dart';
import 'settings_store.dart';

/// Cadangan manual terenkripsi (PRD §16).
///
/// Format file (JSON, ekstensi `.ppbak`):
/// ```
/// { "format": "pengingat-pribadi-backup", "version": 1,
///   "kdf": {"name": "pbkdf2-hmac-sha256", "iterations": N, "salt": b64},
///   "cipher": {"name": "aes-256-gcm", "nonce": b64},
///   "data": b64(ciphertext + tag 16 byte) }
/// ```
/// Isi terdekripsi: JSON ter-gzip berisi versi skema, waktu pembuatan,
/// tabel kegiatan/kemunculan/kelompok impor, pengaturan, dan checksum
/// SHA-256. Riwayat chat, model, dan file sumber tidak ikut.
///
/// Kata sandi tidak disimpan di mana pun. Lupa kata sandi = cadangan tidak
/// bisa dipulihkan.
class BackupService implements BackupPort {
  BackupService({
    required this.db,
    required this.clock,
    required this.settings,
    required this.afterRestore,
    this.iterations = defaultIterations,
    Random? random,
  }) : _random = random ?? Random.secure();

  static const String formatName = 'pengingat-pribadi-backup';
  static const int formatVersion = 1;
  static const String fileExtension = 'ppbak';

  /// PBKDF2-HMAC-SHA256 dengan iterasi tinggi (rekomendasi OWASP 2023).
  static const int defaultIterations = 600000;
  static const int minPasswordLength = 8;

  /// Tabel data yang wajib ada di cadangan, dalam urutan pemulihan.
  static const List<String> tables = [
    'events',
    'occurrences',
    'import_batches',
  ];

  /// Tabel tambahan skema v2 (Tahap C). Cadangan lama tanpa tabel ini
  /// tetap bisa dipulihkan (dianggap kosong).
  static const List<String> optionalTables = [
    'import_records',
    'import_presets',
    // Skema v3: kategori yang bisa diubah. Cadangan lama tanpa tabel ini
    // mempertahankan kategori yang ada di HP.
    'categories',
  ];

  static const List<String> _allTables = [...tables, ...optionalTables];

  final Database db;
  final Clock clock;
  final SettingsStore settings;

  /// Membatalkan alarm lama dan menyusun ulang jadwal setelah pemulihan.
  final Future<void> Function() afterRestore;
  final Random _random;
  final int iterations;

  static final List<int> _aad = utf8.encode('$formatName/$formatVersion');

  Uint8List _randomBytes(int n) =>
      Uint8List.fromList(List.generate(n, (_) => _random.nextInt(256)));

  static Future<SecretKey> _deriveKey(
    String password,
    List<int> salt,
    int iterations,
  ) async {
    // Dijalankan di isolate terpisah agar UI tidak membeku.
    final bytes = await Isolate.run(() async {
      final kdf = Pbkdf2(
        macAlgorithm: Hmac.sha256(),
        iterations: iterations,
        bits: 256,
      );
      final key = await kdf.deriveKeyFromPassword(
        password: password,
        nonce: salt,
      );
      return key.extractBytes();
    });
    return SecretKey(bytes);
  }

  Future<Map<String, Object?>> _snapshot() async {
    final data = <String, Object?>{};
    for (final t in _allTables) {
      data[t] = await db.query(t);
    }
    return {
      'schemaVersion': AgendaDatabase.schemaVersion,
      'appVersion': AppInfo.version,
      'createdAt': localKey(clock.now()),
      'tables': data,
      'settings': {
        'displayName': settings.displayName,
        'hideOnLockScreen': settings.hideOnLockScreen,
      },
      'checksum': await _checksum(data),
    };
  }

  static Future<String> _checksum(Object? tablesJson) async {
    final hash = await Sha256().hash(utf8.encode(jsonEncode(tablesJson)));
    return hash.bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  @override
  Future<Uint8List> create(String password) async {
    if (password.length < minPasswordLength) {
      throw const BackupException(
        'Kata sandi minimal $minPasswordLength karakter.',
      );
    }
    final clear = gzip.encode(utf8.encode(jsonEncode(await _snapshot())));
    final salt = _randomBytes(16);
    final nonce = _randomBytes(12);
    final key = await _deriveKey(password, salt, iterations);
    final box = await AesGcm.with256bits().encrypt(
      clear,
      secretKey: key,
      nonce: nonce,
      aad: _aad,
    );
    final envelope = {
      'format': formatName,
      'version': formatVersion,
      'kdf': {
        'name': 'pbkdf2-hmac-sha256',
        'iterations': iterations,
        'salt': base64Encode(salt),
      },
      'cipher': {'name': 'aes-256-gcm', 'nonce': base64Encode(nonce)},
      'data': base64Encode([...box.cipherText, ...box.mac.bytes]),
    };
    return Uint8List.fromList(utf8.encode(jsonEncode(envelope)));
  }

  @override
  Future<BackupPreview> inspect(Uint8List bytes, String password) async {
    const broken = BackupException(
      'File ini bukan cadangan RITME atau sudah rusak.',
    );
    Map<String, Object?> envelope;
    try {
      envelope = (jsonDecode(utf8.decode(bytes)) as Map)
          .cast<String, Object?>();
    } on Object {
      throw broken;
    }
    if (envelope['format'] != formatName) throw broken;
    final version = envelope['version'];
    if (version is! int || version > formatVersion) {
      throw const BackupException(
        'Cadangan dibuat oleh versi aplikasi yang lebih baru. '
        'Perbarui aplikasi lalu coba lagi.',
      );
    }
    List<int> clear;
    try {
      final kdf = (envelope['kdf']! as Map).cast<String, Object?>();
      final cipher = (envelope['cipher']! as Map).cast<String, Object?>();
      final salt = base64Decode(kdf['salt']! as String);
      final nonce = base64Decode(cipher['nonce']! as String);
      final data = base64Decode(envelope['data']! as String);
      if (data.length < 16) throw broken;
      final key = await _deriveKey(password, salt, kdf['iterations']! as int);
      clear = await AesGcm.with256bits().decrypt(
        SecretBox(
          data.sublist(0, data.length - 16),
          nonce: nonce,
          mac: Mac(data.sublist(data.length - 16)),
        ),
        secretKey: key,
        aad: _aad,
      );
    } on SecretBoxAuthenticationError {
      throw const BackupException(
        'Kata sandi salah atau file cadangan rusak. Tidak ada data yang diubah.',
      );
    } on BackupException {
      rethrow;
    } on Object {
      throw broken;
    }

    Map<String, Object?> payload;
    try {
      payload = (jsonDecode(utf8.decode(gzip.decode(clear))) as Map)
          .cast<String, Object?>();
    } on Object {
      throw broken;
    }
    final schema = payload['schemaVersion'];
    if (schema is! int || schema > AgendaDatabase.schemaVersion) {
      throw const BackupException(
        'Cadangan memakai format data yang lebih baru. Perbarui aplikasi.',
      );
    }
    final tablesJson = payload['tables'];
    if (tablesJson is! Map ||
        !tables.every((t) => tablesJson[t] is List) ||
        !optionalTables.every(
          (t) => tablesJson[t] == null || tablesJson[t] is List,
        ) ||
        await _checksum(tablesJson) != payload['checksum']) {
      throw broken;
    }
    int count(String t) => (tablesJson[t] as List).length;
    final createdAt = payload['createdAt'];
    return BackupPreview(
      createdAt: createdAt is String ? parseLocalKey(createdAt) : clock.now(),
      appVersion: (payload['appVersion'] as String?) ?? '?',
      eventCount: count('events'),
      occurrenceCount: count('occurrences'),
      batchCount: count('import_batches'),
      payload: payload,
    );
  }

  /// Lokasi cadangan otomatis pra-pemulihan (penyimpanan internal aplikasi).
  Future<File> preRestoreFile() async {
    final dir = File(db.path).parent.path;
    return File('$dir/sebelum_pemulihan.json.gz');
  }

  @override
  Future<void> restore(BackupPreview preview) async {
    // 1. Simpan data sekarang lebih dulu (tidak terenkripsi, hanya di
    //    penyimpanan internal aplikasi yang tidak bisa dibaca aplikasi lain).
    final before = await _snapshot();
    final file = await preRestoreFile();
    await file.writeAsBytes(gzip.encode(utf8.encode(jsonEncode(before))));

    // 2. Ganti seluruh data dalam satu transaksi: gagal = data lama utuh.
    final tablesJson = (preview.payload['tables']! as Map)
        .cast<String, Object?>();
    await db.transaction((txn) async {
      for (final t in _allTables.reversed) {
        if (t == 'categories' && tablesJson[t] == null) continue;
        await txn.delete(t);
      }
      for (final t in _allTables) {
        final rows = tablesJson[t] as List?;
        if (rows == null) continue;
        final batch = txn.batch();
        for (final row in rows) {
          batch.insert(t, (row as Map).cast<String, Object?>());
        }
        await batch.commit(noResult: true);
      }
    });

    // 3. Pengaturan, lalu susun ulang alarm.
    final saved = (preview.payload['settings'] as Map?)
        ?.cast<String, Object?>();
    if (saved != null) {
      final name = saved['displayName'];
      if (name is String) await settings.setDisplayName(name);
      final hide = saved['hideOnLockScreen'];
      if (hide is bool) await settings.setHideOnLockScreen(hide);
    }
    await afterRestore();
  }
}
