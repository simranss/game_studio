import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'database.g.dart';

class GameResults extends Table {
  TextColumn get uid => text()();
  TextColumn get gameId => text()();
  TextColumn get variant => text()();
  BoolColumn get won => boolean()();
  IntColumn get durationSeconds => integer()();
  IntColumn get score => integer().withDefault(const Constant(0))();
  IntColumn get mistakes => integer().withDefault(const Constant(0))();
  DateTimeColumn get playedAt => dateTime()();

  @override
  Set<Column>? get primaryKey => {uid};
}

/// One in-progress game per game type, stored as JSON.
class SavedGames extends Table {
  TextColumn get gameId => text()();
  TextColumn get stateJson => text()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {gameId};
}

/// Small settings and counters (sound on/off, theme, ad counters...).
class KeyValues extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

@DriftDatabase(tables: [GameResults, SavedGames, KeyValues])
class AppDatabase extends _$AppDatabase {
  /// [name] is the app's id: every app has its own database file.
  AppDatabase(String name) : super(_open(name));

  /// For tests: an in-memory database or a hand-made executor.
  AppDatabase.forTesting(super.executor);

  static QueryExecutor _open(String name) {
    // TODO: cover vs code db
    // if (Capabilities.isVsCode) return openVsCodeDatabase();
    return driftDatabase(
      name: name, // file in the app's private storage
      web: DriftWebOptions(
        // Only used if you also publish the game as a website.
        sqlite3Wasm: Uri.parse('sqlite3.wasm'),
        driftWorker: Uri.parse('drift_worker.js'),
      ),
    );
  }

  @override
  int get schemaVersion => 1;
}
