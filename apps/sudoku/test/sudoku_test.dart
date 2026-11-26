import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/sudoku_engine.dart';

void main() {
  test('generated puzzles have exactly one solution', () {
    for (final d in Difficulty.values) {
      final p = generatePuzzle(d, 42);
      expect(countSolutions(p.givens), 1, reason: d.name);
      expect(solve(p.givens), p.solution);
    }
  });

  test('harder levels leave fewer digits', () {
    final easy = generatePuzzle(Difficulty.easy, 9).clues;
    final extreme = generatePuzzle(Difficulty.extreme, 9).clues;
    expect(easy, greaterThan(extreme));
    expect(extreme, lessThanOrEqualTo(25));
  });

  test('same seed gives same puzzle', () {
    final a = generatePuzzle(Difficulty.medium, 7);
    final b = generatePuzzle(Difficulty.medium, 7);
    expect(a.givens, b.givens);
  });
}
