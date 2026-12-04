import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../domain/category_catalog.dart';
import '../presentation/screens/shell/root_shell.dart';
import '../presentation/theme/app_theme.dart';
import 'app_scope.dart';

class JarvisApp extends StatefulWidget {
  const JarvisApp({required this.services, super.key});

  final AppServices services;

  @override
  State<JarvisApp> createState() => _JarvisAppState();
}

class _JarvisAppState extends State<JarvisApp> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Kembali ke aplikasi: data bisa berubah dari tombol notifikasi atau
    // tugas latar; baca ulang dan selaraskan jadwal (zona/izin bisa berubah).
    _lifecycle = AppLifecycleListener(
      onResume: () {
        final s = widget.services;
        s.repository.reload();
        unawaited(s.reminders?.reconcile());
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final services = widget.services;
    return AppScope(
      services: services,
      // Nama, warna, dan ikon kategori bisa diubah pengguna: bangun ulang
      // tampilan setiap kali katalog kategori berubah.
      child: ListenableBuilder(
        listenable: CategoryCatalog.current,
        builder: (context, _) => MaterialApp(
          title: 'RITME',
          debugShowCheckedModeBanner: false,
          navigatorKey: services.navigatorKey,
          scaffoldMessengerKey: services.messengerKey,
          theme: AppTheme.light(),
          locale: const Locale('id'),
          supportedLocales: const [Locale('id')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const RootShell(),
        ),
      ),
    );
  }
}
