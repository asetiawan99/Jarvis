import 'package:flutter/material.dart';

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

  static CategoryStyle of(Category category) => switch (category) {
    Category.pribadi => const CategoryStyle(
      dot: Color(0xFF3B78B0),
      background: AppColors.personalSoft,
      foreground: AppColors.personal,
      icon: Icons.person_outline,
    ),
    Category.kuliah => const CategoryStyle(
      dot: AppColors.primary,
      background: AppColors.primarySoft,
      foreground: AppColors.primaryDeep,
      icon: Icons.school_outlined,
    ),
    Category.pekerjaan => const CategoryStyle(
      dot: Color(0xFFE0A100),
      background: AppColors.warningSoft,
      foreground: AppColors.warning,
      icon: Icons.work_outline,
    ),
  };
}
