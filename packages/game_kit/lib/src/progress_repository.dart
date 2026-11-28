import 'dart:convert';
import 'dart:math' show Random, max, min;

import 'package:drift/drift.dart';

import 'database.dart';

/// The only class the UI talks to for persistence. Swapping Drift for
/// something else later would only touch this file.
class ProgressRepository {
  final AppDatabase db;
  ProgressRepository(this.db);

  static String newUid() {
    final r = Random.secure();
    return List.generate(
      16,
      (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  // ---- Results & statistics ---------------------------------------------
  Future<void> recordResult({
    required String gameId,
    required String variant,
    required bool won,
    required int durationSeconds,
    int score = 0,
    int mistakes = 0,
  }) => db
      .into(db.gameResults)
      .insert(
        GameResult(
          uid: newUid(),
          gameId: gameId,
          variant: variant,
          won: won,
          durationSeconds: durationSeconds,
          score: score,
          mistakes: mistakes,
          playedAt: .now(),
        ),
      );

  Future<GameStats> stats(String gameId, {String? variant}) async {
    final query = db.select(db.gameResults)
      ..where((res) => res.gameId.equals(gameId))
      ..orderBy([(res) => OrderingTerm.asc(res.playedAt)]);

    if (variant != null) query.where((res) => res.variant.equals(variant));

    return GameStats.fromResults(await query.get());
  }

  /// Raw history, oldest first, e.g. "every result this month".
  Future<List<GameResult>> results(String gameId, {DateTime? since}) async {
    final query = db.select(db.gameResults)
      ..where((res) => res.gameId.equals(gameId))
      ..orderBy([(res) => OrderingTerm.asc(res.playedAt)]);

    if (since != null) {
      query.where((res) => res.playedAt.isBiggerOrEqualValue(since));
    }

    return query.get();
  }

  // ---- In-progress games --------------------------------------------------
  Future<void> saveGame(String gameId, Map state) => db
      .into(db.savedGames)
      .insertOnConflictUpdate(
        SavedGamesCompanion.insert(
          gameId: gameId,
          stateJson: jsonEncode(state),
          updatedAt: .now(),
        ),
      );

  Future<Map?> loadGame(String gameId) async {
    final row = await (db.select(
      db.savedGames,
    )..where((savedGame) => savedGame.gameId.equals(gameId))).getSingleOrNull();

    return row == null ? null : jsonDecode(row.stateJson) as Map;
  }

  Future<void> clearGame(String gameId) => (db.delete(
    db.savedGames,
  )..where((savedGame) => savedGame.gameId.equals(gameId))).go();

  // ---- Key/value settings -------------------------------------------------
  Future<String?> getValue(String key) async => (await (db.select(
    db.keyValues,
  )..where((k) => k.key.equals(key))).getSingleOrNull())?.value;

  Future<void> setValue(String key, String value) => db
      .into(db.keyValues)
      .insertOnConflictUpdate(
        KeyValuesCompanion.insert(key: key, value: value),
      );

  Future<int> getInt(String key) async =>
      int.tryParse(await getValue(key) ?? '') ?? 0;

  Future<void> setInt(String key, int value) => setValue(key, '$value');
}

/// Everything a statistics screen shows, computed from the history.
/// A pure function of the rows, so it is easy to unit-test.
class GameStats {
  final int played, won;
  final int? bestSeconds, bestScore;
  final int currentStreak, bestStreak;

  /// wins without mistakes
  final int flawless;

  const GameStats({
    required this.played,
    required this.won,
    this.bestSeconds,
    this.bestScore,
    this.currentStreak = 0,
    this.bestStreak = 0,
    this.flawless = 0,
  });

  double get winRate => played == 0 ? 0 : won / played;

  factory GameStats.fromResults(List<GameResult> results) {
    int? bestSeconds, bestScore;
    var won = 0, flawless = 0, streak = 0, bestStreak = 0;

    for (final result in results) {
      if (result.won) {
        won++;
        streak++;
        bestStreak = max(bestStreak, streak);
        if (result.mistakes == 0) flawless++;
        bestSeconds = min(
          bestSeconds ?? result.durationSeconds,
          result.durationSeconds,
        );
        bestScore = max(bestScore ?? result.score, result.score);
      } else {
        // a loss (or an abandoned game) breaks the streak
        streak = 0;
      }
    }

    return GameStats(
      played: results.length,
      won: won,
      bestSeconds: bestSeconds,
      bestScore: bestScore,
      currentStreak: streak,
      bestStreak: bestStreak,
      flawless: flawless,
    );
  }
}
