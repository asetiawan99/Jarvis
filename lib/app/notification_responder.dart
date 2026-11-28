import 'package:flutter/material.dart';

import '../domain/agenda_repository.dart';
import '../domain/clock.dart';
import '../domain/reminder_ports.dart';
import '../presentation/format/id_format.dart';
import 'routes.dart';

/// Menangani ketukan notifikasi dan tombol aksinya (PRD §10).
/// Tombol membuka aplikasi lebih dulu, sehingga saat HP terkunci Android
/// meminta buka kunci sebelum aksi dijalankan.
class NotificationResponder {
  NotificationResponder({
    required this.clock,
    required this.repository,
    required this.navigatorKey,
    required this.messengerKey,
  });

  final Clock clock;
  final AgendaRepository repository;
  final GlobalKey<NavigatorState> navigatorKey;
  final GlobalKey<ScaffoldMessengerState> messengerKey;

  Future<void> handle({String? actionId, String? payload}) async {
    final occurrenceId = payload;
    if (occurrenceId == null || occurrenceId.isEmpty) return;
    final occurrence = await repository.occurrence(occurrenceId);
    if (occurrence == null) {
      _say('Kegiatan ini sudah dihapus.');
      return;
    }
    switch (actionId) {
      case NotificationActionIds.done:
        await repository.markDone(occurrenceId);
        _say('"${occurrence.title}" ditandai selesai.');
      case NotificationActionIds.snooze10:
        if (!occurrence.isActive) {
          _say('Kegiatan ini sudah selesai; tidak bisa ditunda.');
          return;
        }
        final until = clock.now().add(const Duration(minutes: 10));
        await repository.snooze(occurrenceId, until);
        _say('Pengingat ditunda ke ${IdFormat.time(until)}.');
      default:
        final context = navigatorKey.currentContext;
        if (context != null && context.mounted) {
          await AppRoutes.openDetail(context, occurrenceId);
        }
    }
  }

  void _say(String message) {
    messengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}
