import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/app_scope.dart';
import 'data/sample_agenda_repository.dart';
import 'data/settings_store.dart';
import 'domain/clock.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  const clock = SystemClock();
  final services = AppServices(
    clock: clock,
    repository: SampleAgendaRepository(clock),
    settings: SettingsStore(prefs),
  );
  runApp(JarvisApp(services: services));
}
