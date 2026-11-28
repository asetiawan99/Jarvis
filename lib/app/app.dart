import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../presentation/screens/shell/root_shell.dart';
import '../presentation/theme/app_theme.dart';
import 'app_scope.dart';

class JarvisApp extends StatelessWidget {
  const JarvisApp({required this.services, super.key});

  final AppServices services;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      services: services,
      child: MaterialApp(
        title: 'Pengingat Pribadi',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        locale: const Locale('id'),
        supportedLocales: const [Locale('id')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const RootShell(),
      ),
    );
  }
}
