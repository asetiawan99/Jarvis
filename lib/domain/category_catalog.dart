import 'package:flutter/foundation.dart' hide Category;

import 'models.dart';

/// Isi satu kategori yang bisa diubah pengguna (Pengaturan → Kategori).
@immutable
class CategoryInfo {
  const CategoryInfo({
    required this.id,
    required this.label,
    required this.color,
    required this.icon,
    this.keywords = const [],
    this.alert = AlertType.notification,
    this.sort = 0,
  });

  final String id;
  final String label;

  /// Indeks palet warna kategori (lihat `CategoryPalette` di tema).
  final int color;

  /// Kunci ikon (lihat `CategoryIcons` di tema).
  final String icon;

  /// Kata kunci tambahan untuk menebak kategori dari chat dan impor.
  /// Nama kategori selalu ikut dipakai.
  final List<String> keywords;

  /// Jenis pengingat bawaan untuk kegiatan baru di kategori ini.
  final AlertType alert;
  final int sort;

  Category get category => Category(id);

  CategoryInfo copyWith({
    String? label,
    int? color,
    String? icon,
    List<String>? keywords,
    AlertType? alert,
    int? sort,
  }) => CategoryInfo(
    id: id,
    label: label ?? this.label,
    color: color ?? this.color,
    icon: icon ?? this.icon,
    keywords: keywords ?? this.keywords,
    alert: alert ?? this.alert,
    sort: sort ?? this.sort,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'label': label,
    'color': color,
    'icon': icon,
    'keywords': keywords,
    'alert': alert.name,
    'sort': sort,
  };

  static CategoryInfo fromJson(Map<String, Object?> j) => CategoryInfo(
    id: j['id']! as String,
    label: j['label']! as String,
    color: (j['color'] as int?) ?? 0,
    icon: (j['icon'] as String?) ?? 'label',
    keywords: [
      for (final k in (j['keywords'] as List?) ?? const []) k as String,
    ],
    alert: AlertType.values.asNameMap()[j['alert']] ?? AlertType.notification,
    sort: (j['sort'] as int?) ?? 0,
  );

  @override
  bool operator ==(Object other) =>
      other is CategoryInfo &&
      other.id == id &&
      other.label == label &&
      other.color == color &&
      other.icon == icon &&
      listEquals(other.keywords, keywords) &&
      other.alert == alert &&
      other.sort == sort;

  @override
  int get hashCode => Object.hash(
    id,
    label,
    color,
    icon,
    Object.hashAll(keywords),
    alert,
    sort,
  );
}

/// Daftar kategori yang sedang berlaku. Satu instans dipakai seluruh
/// aplikasi ([current]); dimuat dari database saat aplikasi dibuka dan
/// diperbarui setiap kali pengguna mengubah kategori.
class CategoryCatalog extends ChangeNotifier {
  CategoryCatalog([List<CategoryInfo>? items]) {
    _set(items ?? defaultCategories);
  }

  /// Katalog yang dipakai `Category.label`, tampilan, chat, dan impor.
  static CategoryCatalog current = CategoryCatalog();

  List<CategoryInfo> _items = const [];
  Map<String, CategoryInfo> _byId = const {};

  List<CategoryInfo> get items => _items;
  List<Category> get categories => [for (final i in _items) i.category];

  void _set(List<CategoryInfo> items) {
    final sorted = [...items]..sort((a, b) => a.sort.compareTo(b.sort));
    _items = List.unmodifiable(sorted);
    _byId = {for (final i in sorted) i.id: i};
  }

  /// Ganti seluruh isi (setelah dimuat atau diubah di database).
  void replaceAll(List<CategoryInfo> items) {
    _set(items.isEmpty ? defaultCategories : items);
    notifyListeners();
  }

  bool contains(Category c) => _byId.containsKey(c.id);

  /// Info kategori; kategori yang tidak dikenal (mis. dari cadangan lama)
  /// tetap tampil dengan namanya sendiri dan warna netral.
  CategoryInfo infoOf(Category c) =>
      _byId[c.id] ??
      CategoryInfo(
        id: c.id,
        label: _labelFromId(c.id),
        color: -1,
        icon: 'label',
      );

  /// Kategori pertama yang kata kuncinya muncul di [text]. Kata kunci yang
  /// lebih panjang/spesifik menang ("rapat koordinasi" mengalahkan "rapat").
  Category? match(String text) {
    final lower = ' ${_normalize(text)} ';
    Category? best;
    var bestLength = 0;
    for (final info in _items) {
      for (final word in keywordsOf(info)) {
        final w = _normalize(word);
        // Sama panjang: kategori yang lebih bawah (lebih khusus, mis.
        // "yayasan" vs "rapat") menang.
        if (w.isEmpty || w.length < bestLength) continue;
        // Kata kunci pendek ("tu", "tps") harus utuh agar "tugas" tidak
        // terbaca "tu"; yang lebih panjang cukup awal kata ("rapat" →
        // "rapatnya").
        final end = w.length <= 3 ? r'($|[^a-z0-9])' : '';
        if (RegExp('(^|[^a-z0-9])${RegExp.escape(w)}$end').hasMatch(lower)) {
          best = info.category;
          bestLength = w.length;
        }
      }
    }
    return best;
  }

  /// Nama kategori + kata kunci tambahannya.
  static List<String> keywordsOf(CategoryInfo info) => [
    info.label,
    ...info.keywords,
  ];

  /// Kategori yang namanya persis (tanpa beda huruf besar) [label].
  Category? byLabel(String label) {
    final l = _normalize(label);
    for (final i in _items) {
      if (_normalize(i.label) == l) return i.category;
    }
    return null;
  }

  static String _normalize(String s) => s
      .toLowerCase()
      .replaceAll(RegExp(r'\s*/\s*'), ' / ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static String _labelFromId(String id) {
    final words = id.split('_').where((w) => w.isNotEmpty);
    return words.map((w) => w[0].toUpperCase() + w.substring(1)).join(' ');
  }
}

/// Jenis pengingat bawaan kategori untuk kegiatan baru dari chat/impor.
AlertType defaultAlertFor(Category c) =>
    CategoryCatalog.current.infoOf(c).alert;

/// Kategori bawaan: tiga kategori awal ditambah enam kategori dari
/// pemilik produk (keputusan 30 Nov 2026). ID tetap; nama dan lainnya
/// boleh diubah pengguna.
const List<CategoryInfo> defaultCategories = [
  CategoryInfo(
    id: 'pribadi',
    label: 'Pribadi',
    color: 0,
    icon: 'person',
    keywords: ['personal'],
    sort: 0,
  ),
  CategoryInfo(
    id: 'kuliah',
    label: 'Kuliah',
    color: 1,
    icon: 'school',
    keywords: [
      'kelas',
      'tugas',
      'ujian',
      'dosen',
      'belajar',
      'praktikum',
      'skripsi',
      'kampus',
    ],
    sort: 1,
  ),
  CategoryInfo(
    id: 'pekerjaan',
    label: 'Pekerjaan',
    color: 2,
    icon: 'work',
    keywords: [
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
    sort: 2,
  ),
  CategoryInfo(
    id: 'rapat_event',
    label: 'Rapat Event',
    color: 3,
    icon: 'event',
    keywords: ['event', 'acara', 'panitia', 'kepanitiaan'],
    alert: AlertType.alarm,
    sort: 3,
  ),
  CategoryInfo(
    // ID lama tetap (data yang sudah ada); nama dikoreksi pemilik produk
    // 4 Des 2026: "Agenda Yayasan", bukan "Agenda Yayan".
    id: 'agenda_yayan',
    label: 'Agenda Yayasan',
    color: 4,
    icon: 'assignment',
    keywords: ['yayasan', 'yys'],
    alert: AlertType.alarm,
    sort: 4,
  ),
  CategoryInfo(
    id: 'rapat_koordinasi',
    label: 'Rapat Koordinasi',
    color: 5,
    icon: 'groups',
    keywords: ['rakor', 'koordinasi'],
    alert: AlertType.alarm,
    sort: 5,
  ),
  CategoryInfo(
    id: 'rapat_tu_tps',
    label: 'Rapat TU / TPS',
    color: 6,
    icon: 'folder',
    keywords: ['rapat tu', 'rapat tps', 'tu', 'tps', 'tata usaha'],
    alert: AlertType.alarm,
    sort: 6,
  ),
  CategoryInfo(
    id: 'organisasi',
    label: 'Organisasi',
    color: 7,
    icon: 'diversity',
    keywords: ['ormas', 'komunitas', 'perkumpulan'],
    sort: 7,
  ),
  CategoryInfo(
    id: 'bank',
    label: 'Bank',
    color: 8,
    icon: 'bank',
    keywords: ['setor', 'transfer', 'cicilan', 'tagihan', 'angsuran'],
    alert: AlertType.alarm,
    sort: 8,
  ),
];
