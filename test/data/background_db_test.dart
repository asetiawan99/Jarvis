import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/data/db/agenda_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../sqlite_test_helpers.dart';

void main() {
  setUpAll(initSqliteForTests);

  tearDown(() async {
    final dir = await databaseFactoryFfi.getDatabasesPath();
    await databaseFactoryFfi.deleteDatabase('$dir/${AgendaDatabase.fileName}');
  });

  test('menutup koneksi tugas latar tidak menutup database aplikasi', () async {
    final app = await AgendaDatabase.open(factory: databaseFactoryFfi);
    final background = await AgendaDatabase.open(
      factory: databaseFactoryFfi,
      singleInstance: false,
    );
    expect(identical(app, background), isFalse);
    await background.close();

    // Sebelumnya tugas latar memakai koneksi bersama dan aplikasi lalu
    // gagal dengan "database_closed".
    expect(app.isOpen, isTrue);
    await expectLater(app.query('occurrences', limit: 1), completes);
    await app.close();
  });

  test('pembukaan single instance memang berbagi koneksi', () async {
    final a = await AgendaDatabase.open(factory: databaseFactoryFfi);
    final b = await AgendaDatabase.open(factory: databaseFactoryFfi);
    expect(identical(a, b), isTrue);
    await b.close();
    expect(a.isOpen, isFalse);
  });
}
