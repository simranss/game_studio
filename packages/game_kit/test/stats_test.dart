import 'package:flutter_test/flutter_test.dart';
import 'package:game_kit/game_kit.dart';

void main() {
  test('streaks, bests and flawless wins', () {
    final s = GameStats.fromResults([
      _r(true, secs: 400, score: 700),
      _r(true, secs: 250, score: 900, mistakes: 1),
      _r(true, secs: 300, score: 800),
      _r(false),
      _r(true, secs: 500, score: 500),
    ]);
    expect(s.played, 5);
    expect(s.won, 4);
    expect(s.bestStreak, 3);
    expect(s.currentStreak, 1, reason: 'the loss reset the streak');
    expect(s.bestSeconds, 250);
    expect(s.bestScore, 900);
    expect(s.flawless, 3);
  });
}

GameResult _r(bool won, {int secs = 0, int score = 0, int mistakes = 0}) =>
    GameResult(
      uid: '',
      gameId: '',
      variant: '',
      won: won,
      durationSeconds: secs,
      score: score,
      mistakes: mistakes,
      playedAt: DateTime.now(),
    );
