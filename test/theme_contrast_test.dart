import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/domain/models.dart';
import 'package:jarvis/presentation/theme/tokens.dart';

double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  // PRD §5: teks normal menargetkan kontras minimal 4,5:1.
  const pairs = <String, (Color, Color)>{
    'teks di latar': (AppColors.text, AppColors.background),
    'teks redup di latar': (AppColors.textMuted, AppColors.background),
    'teks redup di permukaan': (AppColors.textMuted, AppColors.surface),
    'teks di kartu berikutnya': (AppColors.text, AppColors.highlight),
    'teks redup di kartu berikutnya': (
      AppColors.textMuted,
      AppColors.highlight,
    ),
    'putih di tombol hijau': (Colors.white, AppColors.primary),
    'hijau di latar ivory': (AppColors.primary, AppColors.background),
    'hijau tua di hijau muda': (AppColors.primaryDeep, AppColors.primarySoft),
    'hijau tua di permukaan': (AppColors.primaryDeep, AppColors.surface),
    'aksen di snackbar': (AppColors.onDarkAccent, AppColors.text),
    'bahaya di bahaya lembut': (AppColors.danger, AppColors.dangerSoft),
    'sukses di sukses lembut': (AppColors.success, AppColors.successSoft),
    'peringatan di peringatan lembut': (
      AppColors.warning,
      AppColors.warningSoft,
    ),
    'putih di snackbar': (Colors.white, AppColors.text),
  };

  for (final entry in pairs.entries) {
    test('kontras ${entry.key} ≥ 4,5:1', () {
      final (fg, bg) = entry.value;
      expect(contrast(fg, bg), greaterThanOrEqualTo(4.5));
    });
  }

  for (final c in Category.values) {
    test('chip kategori ${c.label} ≥ 4,5:1', () {
      final s = CategoryStyle.of(c);
      expect(contrast(s.foreground, s.background), greaterThanOrEqualTo(4.5));
    });
  }

  // Palet kategori (12 warna): label/filter belum dipilih dan filter
  // terpilih (teks putih di warna gelap kategori).
  for (var i = 0; i < CategoryPalette.colors.length; i++) {
    final c = CategoryPalette.colors[i];
    test('palet kategori #$i: teks di latar lembut ≥ 4,5:1', () {
      expect(contrast(c.foreground, c.background), greaterThanOrEqualTo(4.5));
    });
    test('palet kategori #$i: putih di filter terpilih ≥ 4,5:1', () {
      expect(contrast(Colors.white, c.foreground), greaterThanOrEqualTo(4.5));
    });
  }
}
