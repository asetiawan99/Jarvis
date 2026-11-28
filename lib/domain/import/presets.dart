/// Preset pemetaan impor yang bisa disimpan dan diedit (PRD §13).
class ImportPreset {
  const ImportPreset({
    required this.id,
    required this.name,
    required this.kind,
    required this.body,
    required this.updatedAt,
  });

  final String id;
  final String name;

  /// `roster` atau `table`.
  final String kind;
  final Map<String, Object?> body;
  final DateTime updatedAt;
}

abstract interface class ImportPresetStore {
  Future<List<ImportPreset>> list(String kind);

  /// Menyimpan baru ([id] null) atau menimpa preset yang ada.
  Future<ImportPreset> save({
    String? id,
    required String name,
    required String kind,
    required Map<String, Object?> body,
  });

  Future<void> delete(String id);
}

/// Versi memori untuk test.
class MemoryImportPresetStore implements ImportPresetStore {
  final Map<String, ImportPreset> _items = {};
  int _seq = 0;

  @override
  Future<List<ImportPreset>> list(String kind) async =>
      _items.values.where((p) => p.kind == kind).toList()
        ..sort((a, b) => a.name.compareTo(b.name));

  @override
  Future<ImportPreset> save({
    String? id,
    required String name,
    required String kind,
    required Map<String, Object?> body,
  }) async {
    final p = ImportPreset(
      id: id ?? 'p${_seq++}',
      name: name,
      kind: kind,
      body: body,
      updatedAt: DateTime.now(),
    );
    _items[p.id] = p;
    return p;
  }

  @override
  Future<void> delete(String id) async => _items.remove(id);
}
