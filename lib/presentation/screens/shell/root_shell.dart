import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../app/routes.dart';
import '../../../domain/clock.dart';
import '../../components/chat_fab.dart';
import '../../components/floating_dock.dart';
import '../../theme/tokens.dart';
import '../agenda/agenda_screen.dart';
import '../home/home_screen.dart';
import '../settings/settings_screen.dart';

/// Kerangka halaman utama: Beranda, Agenda, Pengaturan + dock + tombol chat.
class RootShell extends StatefulWidget {
  const RootShell({super.key});

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  static const _items = [
    DockItem(
      label: 'Beranda',
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
    ),
    DockItem(
      label: 'Agenda',
      icon: Icons.calendar_today_outlined,
      activeIcon: Icons.calendar_today_rounded,
    ),
    DockItem(
      label: 'Pengaturan',
      icon: Icons.settings_outlined,
      activeIcon: Icons.settings_rounded,
    ),
  ];

  int _index = 0;
  ValueNotifier<DateTime>? _selectedDate;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _selectedDate ??= ValueNotifier(dateOnly(AppScope.of(context).clock.now()));
  }

  @override
  void dispose() {
    _selectedDate?.dispose();
    super.dispose();
  }

  void _select(int i) => setState(() => _index = i);

  void _showAgenda(DateTime day) {
    _selectedDate!.value = dateOnly(day);
    _select(1);
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final pad = MediaQuery.paddingOf(context);
    final dockBottom = pad.bottom + 12;
    // Tombol chat hanya di Beranda (keputusan pengguna 29 Nov 2026, setelah
    // uji Galaxy A26). Asisten tetap bisa dibuka dari Pengaturan.
    final showChat = _index == 0;

    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(0); // back Android kembali ke Beranda dulu
      },
      child: Scaffold(
        // Dock di slot bawah Scaffold agar snackbar muncul di atasnya,
        // sementara konten tetap mengalir di belakang dock.
        extendBody: true,
        backgroundColor: AppColors.background,
        bottomNavigationBar: Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, dockBottom),
          child: FloatingDock(
            items: _items,
            currentIndex: _index,
            onSelected: _select,
          ),
        ),
        body: Stack(
          children: [
            Positioned.fill(
              child: IndexedStack(
                index: _index,
                children: [
                  HomeScreen(
                    selectedDate: _selectedDate!,
                    onSeeAll: _showAgenda,
                  ),
                  AgendaScreen(selectedDate: _selectedDate!),
                  const SettingsScreen(),
                ],
              ),
            ),
            if (showChat)
              Positioned.fill(
                child: DraggableChatButton(
                  settings: services.settings,
                  bottomInset: dockBottom + FloatingDock.height,
                  onOpen: () => AppRoutes.openChat(context),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
