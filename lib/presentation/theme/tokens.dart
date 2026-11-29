import 'package:flutter/material.dart';

import '../../domain/category_catalog.dart';
import '../../domain/models.dart';

/// Token warna RITME (logo Poros: hijau tua #144B45 dan ivory #F6F5F0).
/// Menggantikan palet ungu mockup v1.1 atas keputusan pengguna
/// (29 Nov 2026). Kontras diuji di test/theme_contrast_test.dart.
abstract final class AppColors {
  /// Ivory logo.
  static const background = Color(0xFFF6F5F0);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceMuted = Color(0xFFECEBE4);

  /// Hijau tua logo (tombol, aksen, tautan).
  static const primary = Color(0xFF144B45);

  /// Hijau lebih gelap untuk teks di atas [primarySoft].
  static const primaryDeep = Color(0xFF0E3833);

  /// Hijau muda untuk latar chip, pilihan, dan gelembung chat.
  static const primarySoft = Color(0xFFDCEBE6);

  /// Latar kartu "Kegiatan berikutnya" (hijau sage selaras logo).
  static const highlight = Color(0xFFCCE3D9);

  /// Aksen terang di atas latar gelap (aksi snackbar).
  static const onDarkAccent = Color(0xFF9FD4C3);
  static const text = Color(0xFF1A2422);
  static const textMuted = Color(0xFF56605D);
  static const outline = Color(0xFFD8D9D1);
  static const danger = Color(0xFFB3261E);
  static const dangerSoft = Color(0xFFFCE8E6);
  static const success = Color(0xFF1F6B48);
  static const successSoft = Color(0xFFDDF3E8);
  static const warning = Color(0xFF7A5300);
  static const warningSoft = Color(0xFFFFF1C7);

  /// Kategori Pribadi: biru agar tidak tertukar dengan hijau merek.
  static const personal = Color(0xFF24507A);
  static const personalSoft = Color(0xFFE1EAF4);
}

abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;

  /// Padding horizontal layar (PRD §5: 16–20 dp).
  static const double screen = 20;

  /// Ruang bawah agar dock dan tombol chat tidak menutupi konten.
  static const double bottomClearance = 168;
}

abstract final class AppRadius {
  static const double card = 22;
  static const double cardLarge = 24;
  static const double field = 16;
  static const double pill = 999;
}

abstract final class AppShadows {
  static const soft = [
    BoxShadow(color: Color(0x14000000), blurRadius: 16, offset: Offset(0, 4)),
  ];
  static const floating = [
    BoxShadow(color: Color(0x22000000), blurRadius: 24, offset: Offset(0, 8)),
  ];
}

/// Sentuhan minimum 48 × 48 dp (PRD §5).
const double kMinTouch = 48;

/// Warna kategori selalu disertai nama dan ikon.
class CategoryStyle {
  const CategoryStyle({
    required this.dot,
    required this.background,
    required this.foreground,
    required this.icon,
  });

  final Color dot;
  final Color background;
  final Color foreground;
  final IconData icon;

  /// Gaya kategori dari katalog saat ini (nama, warna, dan ikon bisa
  /// diubah pengguna di Pengaturan → Kategori).
  static CategoryStyle of(Category category) =>
      fromInfo(CategoryCatalog.current.infoOf(category));

  static CategoryStyle fromInfo(CategoryInfo info) {
    final c = CategoryPalette.of(info.color);
    return CategoryStyle(
      dot: c.dot,
      background: c.background,
      foreground: c.foreground,
      icon: CategoryIcons.of(info.icon),
    );
  }
}

/// Satu warna kategori: titik/aksen, latar lembut, dan teks di atas latar.
class CategoryColor {
  const CategoryColor(this.dot, this.background, this.foreground);

  final Color dot;
  final Color background;
  final Color foreground;
}

/// Palet warna kategori, serasi dengan hijau-ivory RITME (disetujui
/// pemilik produk 30 Nov 2026). Indeks disimpan di database; jangan
/// mengubah urutan, hanya menambah di belakang.
abstract final class CategoryPalette {
  static const List<CategoryColor> colors = [
    CategoryColor(Color(0xFF3B78B0), Color(0xFFE1EAF4), Color(0xFF24507A)),
    CategoryColor(Color(0xFF1F7A6E), Color(0xFFDDF0EC), Color(0xFF0F4A42)),
    CategoryColor(Color(0xFFC98A00), Color(0xFFFFF1C7), Color(0xFF7A5300)),
    CategoryColor(Color(0xFF7B5EA7), Color(0xFFEEE8F7), Color(0xFF4B3570)),
    CategoryColor(Color(0xFFD0553F), Color(0xFFFBE6E1), Color(0xFF8A2E1E)),
    CategoryColor(Color(0xFF1B8A9E), Color(0xFFDDF2F6), Color(0xFF0E5562)),
    CategoryColor(Color(0xFF8C6A43), Color(0xFFF2EADF), Color(0xFF5A4127)),
    CategoryColor(Color(0xFFC2477E), Color(0xFFF9E3ED), Color(0xFF7D2550)),
    CategoryColor(Color(0xFF4F5D9E), Color(0xFFE6E9F5), Color(0xFF2F3A6B)),
    CategoryColor(Color(0xFF6E8B2F), Color(0xFFECF2DD), Color(0xFF445A17)),
    CategoryColor(Color(0xFFE07A1F), Color(0xFFFCEBDB), Color(0xFF8A440A)),
    CategoryColor(Color(0xFF5F6B73), Color(0xFFE8ECEE), Color(0xFF3A444A)),
  ];

  /// Untuk kategori yang tidak dikenal (indeks negatif/di luar palet).
  static const neutral = CategoryColor(
    Color(0xFF888780),
    AppColors.surfaceMuted,
    Color(0xFF444441),
  );

  static CategoryColor of(int index) =>
      index >= 0 && index < colors.length ? colors[index] : neutral;
}

/// Ikon yang bisa dipilih untuk kategori (kunci disimpan di database).
abstract final class CategoryIcons {
  static const Map<String, IconData> icons = {
    'person': Icons.person_outline,
    'school': Icons.school_outlined,
    'work': Icons.work_outline,
    'event': Icons.event_outlined,
    'assignment': Icons.assignment_ind_outlined,
    'groups': Icons.groups_outlined,
    'folder': Icons.folder_outlined,
    'diversity': Icons.diversity_3_outlined,
    'bank': Icons.account_balance_outlined,
    'payments': Icons.payments_outlined,
    'home': Icons.home_outlined,
    'favorite': Icons.favorite_outline,
    'star': Icons.star_outline,
    'flag': Icons.flag_outlined,
    'medical': Icons.medical_services_outlined,
    'sports': Icons.sports_soccer_outlined,
    'shopping': Icons.shopping_bag_outlined,
    'mosque': Icons.mosque_outlined,
    'celebration': Icons.celebration_outlined,
    'car': Icons.directions_car_outlined,
    'label': Icons.label_outline,
  };

  static IconData of(String key) => icons[key] ?? Icons.label_outline;
}
