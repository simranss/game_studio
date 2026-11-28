import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:game_kit/game_kit.dart';

BackupService _backup(AppDatabase db, {String app = 'sudoku'}) =>
    BackupService(db, appId: app, appName: 'Sudoku');

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late AppDatabase phoneDb, tabletDb;

  setUp(() {
    phoneDb = AppDatabase.forTesting(NativeDatabase.memory());
    tabletDb = AppDatabase.forTesting(NativeDatabase.memory());
  });
  tearDown(() async {
    await phoneDb.close();
    await tabletDb.close();
  });

  test('export → import moves progress and never duplicates', () async {
    final phone = ProgressRepository(phoneDb);
    await phone.recordResult(
      gameId: 'sudoku',
      variant: 'easy',
      won: true,
      durationSeconds: 300,
    );
    await phone.saveGame('sudoku', {'v': 1});
    await phone.setValue('theme', 'dark');
    await phone.setValue('premium', 'true'); // must NOT be exported

    final file = await _backup(phoneDb).exportJson();
    final tablet = _backup(tabletDb);

    final first = await tablet.importJson(file);
    expect(first.results, 1);
    final second = await tablet.importJson(file);
    expect(second.results, 0, reason: 'same uid is ignored');

    final repo = ProgressRepository(tabletDb);
    expect((await repo.stats('sudoku')).won, 1);
    expect(await repo.loadGame('sudoku'), {'v': 1});
    expect(await repo.getValue('theme'), 'dark');
    expect(await repo.getValue('premium'), isNull);
  });

  test('tampered file is rejected', () async {
    await ProgressRepository(phoneDb).recordResult(
      gameId: 'sudoku',
      variant: 'easy',
      won: true,
      durationSeconds: 300,
    );
    final file = (await _backup(phoneDb).exportJson()).replaceFirst(
      '"durationSeconds": 300',
      '"durationSeconds": 1',
    );
    expect(_backup(tabletDb).importJson(file), throwsA(isA<BackupException>()));
  });

  test("another app's backup is refused", () async {
    final file = await _backup(phoneDb, app: 'spider').exportJson();
    expect(_backup(tabletDb).importJson(file), throwsA(isA<BackupException>()));
  });
}
