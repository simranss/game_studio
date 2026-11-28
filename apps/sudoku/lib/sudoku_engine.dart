import 'dart:math' show Random;

/// A Sudoku grid is 81 ints, row by row. 0 = empty, 1..9 = digit.
typedef Grid = List<int>;

int rowOf(int i) => i ~/ 9;
int colOf(int i) => i % 9;
int boxOf(int i) => (rowOf(i) ~/ 3) * 3 + colOf(i) ~/ 3;

/// The 20 cells that share a row, column or box with [i].
final List<List<int>> peers = List.generate(81, (i) {
  return [
    for (var j = 0; j < 81; j++)
      if (j != i &&
          (rowOf(j) == rowOf(i) ||
              colOf(j) == colOf(i) ||
              boxOf(j) == boxOf(i)))
        j,
  ];
}, growable: false);

/// Bitmask of digits still possible at [i]. Bit d (1..9) set = d allowed.
int candidatesMask(Grid g, int i) {
  var used = 0;
  for (final p in peers[i]) {
    used |= 1 << g[p];
  }
  return 0x3FE & ~used; // 0x3FE = bits 1..9
}

bool canPlace(Grid g, int i, int digit) =>
    candidatesMask(g, i) & (1 << digit) != 0;

/// Returns a solved copy of [grid], or null if it has no solution.
Grid? solve(Grid grid) {
  final g = List<int>.of(grid);
  bool search() {
    final i = g.indexOf(0);
    if (i == -1) return true;
    final m = candidatesMask(g, i);
    for (var d = 1; d <= 9; d++) {
      if (m & (1 << d) == 0) continue;
      g[i] = d;
      if (search()) return true;
    }
    g[i] = 0;
    return false;
  }

  return search() ? g : null;
}

/// Counts solutions, stopping at [limit]. Used both to solve and to prove
/// a puzzle has exactly one solution (count == 1).
int countSolutions(Grid grid, {int limit = 2}) {
  final g = List<int>.of(grid);
  var count = 0;

  bool search() {
    // "Minimum remaining values": branch on the most constrained cell.
    var best = -1, bestMask = 0, bestBits = 10;
    for (var i = 0; i < 81; i++) {
      if (g[i] != 0) continue;
      final m = candidatesMask(g, i);
      final bits = _bitCount(m);
      if (bits == 0) return false; // dead end
      if (bits < bestBits) {
        best = i;
        bestMask = m;
        bestBits = bits;
        if (bits == 1) break;
      }
    }
    if (best == -1) {
      count++;
      return count >= limit; // stop early once we know enough
    }
    for (var d = 1; d <= 9; d++) {
      if (bestMask & (1 << d) == 0) continue;
      g[best] = d;
      if (search()) return true;
    }
    g[best] = 0;
    return false;
  }

  search();
  return count;
}

int _bitCount(int m) {
  var c = 0;
  while (m != 0) {
    m &= m - 1;
    c++;
  }
  return c;
}

enum Difficulty {
  easy(40, 1, 10, 600),
  medium(33, 1, 15, 1000),
  hard(28, 1, 25, 1600),
  expert(25, 2, 35, 2400),
  master(23, 4, 50, 3200),
  extreme(21, 8, 70, 4000);

  /// How many digits ("givens") we try to leave on the board.
  final int targetClues;

  /// Removal passes to try; the one that removes the most digits wins.
  /// One pass rarely gets below ~24 clues, so the top levels try more.
  final int attempts;

  /// Points for every correct digit the player places.
  final int cellPoints;

  /// Bonus for finishing, minus one point per second taken.
  final int timeBonus;

  const Difficulty(
    this.targetClues,
    this.attempts,
    this.cellPoints,
    this.timeBonus,
  );

  String get label => name[0].toUpperCase() + name.substring(1);
}

Grid _randomSolvedGrid(Random rng) {
  final g = List<int>.filled(81, 0);
  bool fill(int i) {
    if (i == 81) return true;
    final digits = [1, 2, 3, 4, 5, 6, 7, 8, 9]..shuffle(rng);
    for (final d in digits) {
      if (canPlace(g, i, d)) {
        g[i] = d;
        if (fill(i + 1)) return true;
      }
    }
    g[i] = 0;
    return false;
  }

  fill(0);
  return g;
}

/// Takes digits away in random order, putting back any whose removal
/// would allow a second solution.
Grid _removeDigits(Grid solution, int target, Random rng) {
  final givens = List<int>.of(solution);
  final order = List.generate(81, (i) => i)..shuffle(rng);
  var clues = 81;
  for (final i in order) {
    if (clues <= target) break;
    final backup = givens[i];
    givens[i] = 0;
    if (countSolutions(givens) != 1) {
      givens[i] = backup; // removing it made the puzzle ambiguous
    } else {
      clues--;
    }
  }
  return givens;
}

class Puzzle {
  final Grid givens;
  final Grid solution;
  final Difficulty difficulty;
  final int seed;
  const Puzzle(this.givens, this.solution, this.difficulty, this.seed);

  int get clues => _clues(givens);
}

/// Deterministic: the same seed always gives the same puzzle. That is what
/// makes a "Daily Challenge" possible without a server.
Puzzle generatePuzzle(Difficulty difficulty, int seed) {
  final rng = Random(seed);
  final solution = _randomSolvedGrid(rng);
  Grid? best;
  for (var a = 0; a < difficulty.attempts; a++) {
    final givens = _removeDigits(solution, difficulty.targetClues, rng);
    if (best == null || _clues(givens) < _clues(best)) best = givens;
    if (_clues(best) <= difficulty.targetClues) break;
  }
  return Puzzle(best!, solution, difficulty, seed);
}

int _clues(Grid game) => game.where((v) => v != 0).length;

/// Runs on a background isolate (on web: same thread) so the UI never
/// freezes while an Extreme puzzle is generated.
Puzzle _generate((Difficulty, int) args) => generatePuzzle(args.$1, args.$2);

/// Seed for today's daily puzzle, e.g. 20261029.
int dailySeed(DateTime now) => now.year * 10000 + now.month * 100 + now.day;
