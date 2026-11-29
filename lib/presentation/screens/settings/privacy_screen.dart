import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/app_info.dart';
import '../../components/layout.dart';
import '../../theme/tokens.dart';

/// Kebijakan privasi (UU PDP No. 27/2022), dibawa di dalam aplikasi agar
/// bisa dibaca tanpa internet.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/privacy'),
      builder: (_) => const PrivacyScreen(),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: const ScreenHeader(title: 'Kebijakan privasi'),
      body: FutureBuilder<String>(
        future: rootBundle.loadString('assets/legal/kebijakan_privasi.md'),
        builder: (context, snap) {
          final data = snap.data;
          if (data == null) {
            return const Center(child: CircularProgressIndicator());
          }
          // Markdown sederhana: judul (#), tebal (**), tabel ditampilkan
          // sebagai baris "kolom · kolom".
          final widgets = <Widget>[];
          for (final raw in data.split('\n')) {
            final line = raw.trimRight();
            if (line.isEmpty || RegExp(r'^\|[-| ]+\|$').hasMatch(line)) {
              continue;
            }
            final clean = line.replaceAll('**', '');
            if (clean.startsWith('# ')) {
              widgets.add(Text(clean.substring(2), style: text.headlineSmall));
            } else if (clean.startsWith('## ')) {
              widgets.add(
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.lg),
                  child: Text(clean.substring(3), style: text.titleMedium),
                ),
              );
            } else if (clean.startsWith('|')) {
              final cells = clean
                  .split('|')
                  .map((c) => c.trim())
                  .where((c) => c.isNotEmpty)
                  .toList();
              widgets.add(
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: Text(cells.join(' · '), style: text.bodyMedium),
                ),
              );
            } else {
              widgets.add(
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: Text(clean, style: text.bodyMedium),
                ),
              );
            }
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              0,
              AppSpacing.screen,
              AppSpacing.xxxl,
            ),
            children: widgets,
          );
        },
      ),
    );
  }
}

/// Daftar lisensi paket dan komponen pihak ketiga.
void openLicenses(BuildContext context) => showLicensePage(
  context: context,
  applicationName: 'RITME',
  applicationVersion: AppInfo.version,
  applicationLegalese: 'Reminder Tanggal dan Manajemen Event · Permata Hati',
);
