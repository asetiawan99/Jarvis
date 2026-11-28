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
    'teks di kartu kuning': (AppColors.text, AppColors.warmYellow),
    'putih di tombol ungu': (Colors.white, AppColors.primary),
    'ungu tua di lavender': (AppColors.primaryDeep, AppColors.lavender),
    'ungu tua di permukaan': (AppColors.primaryDeep, AppColors.surface),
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
}
