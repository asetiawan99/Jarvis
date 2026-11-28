import 'package:jarvis/data/db/agenda_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// SQLite di host test (Windows/Linux) lewat FFI.
void initSqliteForTests() => sqfliteFfiInit();

/// Database baru di memori dengan skema aplikasi.
Future<Database> openTestDatabase() => databaseFactoryFfi.openDatabase(
  inMemoryDatabasePath,
  options: AgendaDatabase.options(singleInstance: false),
);
