import 'package:flutter/widgets.dart';

import '../data/settings_store.dart';
import '../domain/agenda_repository.dart';
import '../domain/clock.dart';
import 'chat_controller.dart';
import 'simulation.dart';

/// Layanan aplikasi yang dibagikan ke seluruh layar.
class AppServices {
  AppServices({
    required this.clock,
    required this.repository,
    required this.settings,
    SimulationController? simulation,
    ChatController? chat,
  }) : simulation = simulation ?? SimulationController(),
       chat = chat ?? ChatController(clock: clock, repository: repository);

  final Clock clock;
  final AgendaRepository repository;
  final SettingsStore settings;
  final SimulationController simulation;
  final ChatController chat;
}

class AppScope extends InheritedWidget {
  const AppScope({required this.services, required super.child, super.key});

  final AppServices services;

  static AppServices of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope tidak ditemukan.');
    return scope!.services;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) => oldWidget.services != services;
}
