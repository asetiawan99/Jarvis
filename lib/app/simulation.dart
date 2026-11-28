import 'package:flutter/foundation.dart';

/// Layar yang keadaannya bisa disimulasikan lewat menu debug (A7).
enum SimScreen {
  beranda('Beranda'),
  agenda('Agenda'),
  detail('Detail kegiatan'),
  chat('Chat asisten'),
  imporPilih('Impor: pilih file'),
  kelompokImpor('Kelompok impor');

  const SimScreen(this.label);
  final String label;
}

enum ScreenMode {
  data('Data'),
  loading('Memuat'),
  empty('Kosong'),
  error('Gagal');

  const ScreenMode(this.label);
  final String label;
}

/// Keadaan model lokal untuk SIMULASI tampilan UI-11. Keadaan nyata Tahap A
/// selalu "belum tersedia"; selain itu diberi label simulasi.
enum ModelSimState {
  notInstalled('Belum tersedia (nyata)'),
  loading('Memuat (simulasi)'),
  ready('Siap (simulasi)'),
  failed('Gagal (simulasi)');

  const ModelSimState(this.label);
  final String label;
}

class SimulationController extends ChangeNotifier {
  final Map<SimScreen, ScreenMode> _modes = {};
  ModelSimState _model = ModelSimState.notInstalled;

  ScreenMode modeOf(SimScreen screen) => _modes[screen] ?? ScreenMode.data;

  bool get hasOverrides =>
      _modes.isNotEmpty || _model != ModelSimState.notInstalled;

  void setMode(SimScreen screen, ScreenMode mode) {
    if (mode == ScreenMode.data) {
      _modes.remove(screen);
    } else {
      _modes[screen] = mode;
    }
    notifyListeners();
  }

  ModelSimState get model => _model;

  set model(ModelSimState value) {
    _model = value;
    notifyListeners();
  }

  void resetAll() {
    _modes.clear();
    _model = ModelSimState.notInstalled;
    notifyListeners();
  }
}
