import 'dart:math';

import 'exact_solver.dart';
import 'logic_solver.dart';

/// The five levels with the exact clue ranges from the design document.
enum Difficulty {
  beginner('Beginner', 45, 50, 1, 5, 'Naked & hidden singles'),
  easy('Easy', 38, 44, 1, 10, 'Singles + row / column scanning'),
  medium('Medium', 32, 37, 3, 20, 'Pairs, pointing, box-line'),
  hard('Hard', 27, 31, 4, 30, 'Hidden pairs, X-Wing, colouring'),
  expert('Expert', 22, 26, 5, 50, 'Swordfish, XY-Wing, chains');

  const Difficulty(this.label, this.minClues, this.maxClues, this.targetTier, this.coins, this.techniques);
  final String label;
  final int minClues;
  final int maxClues;
  final int targetTier;
  final int coins;
  final String techniques;

  String get clueText => this == Difficulty.beginner ? '45 - 50 clues' : '$minClues - $maxClues clues';

  static Difficulty byName(String n) => Difficulty.values.firstWhere((d) => d.name == n, orElse: () => Difficulty.easy);
}

class Puzzle {
  Puzzle({required this.givens, required this.solution, required this.difficulty, required this.tier, this.dailyKey});

  final List<int> givens;
  final List<int> solution;
  final Difficulty difficulty;
  final int tier;
  final String? dailyKey;

  int get clues => givens.where((d) => d != 0).length;

  Map<String, dynamic> toJson() => {
    'g': givens.join(),
    's': solution.join(),
    'd': difficulty.name,
    't': tier,
    if (dailyKey != null) 'k': dailyKey,
  };

  static List<int> _parse(String s) => [for (final ch in s.split('')) int.parse(ch)];

  factory Puzzle.fromJson(Map<String, dynamic> j) => Puzzle(
    givens: _parse(j['g'] as String),
    solution: _parse(j['s'] as String),
    difficulty: Difficulty.byName(j['d'] as String),
    tier: (j['t'] as num?)?.toInt() ?? 1,
    dailyKey: j['k'] as String?,
  );
}

class Generator {
  Generator._();

  /// Builds one puzzle for [diff]. Every result:
  ///  * has a clue count inside the level's range,
  ///  * has exactly one solution (verified by [ExactSolver]),
  ///  * is solvable by pure logic with the human techniques in [LogicSolver].
  /// The generator prefers puzzles whose hardest technique matches the level.
  static Puzzle generate(Difficulty diff, Random rng, {int attempts = 250, String? dailyKey}) {
    Puzzle? best;
    var tries = 0;
    while (true) {
      tries++;
      final sol = ExactSolver.randomFullGrid(rng);
      final p = _carve(sol, diff, rng);
      if (p != null) {
        final clues = p.where((d) => d != 0).length;
        if (clues >= diff.minClues && clues <= diff.maxClues) {
          final g = LogicSolver.grade(p, maxTier: diff.targetTier);
          if (g.solved) {
            final cand = Puzzle(givens: p, solution: sol, difficulty: diff, tier: g.tier, dailyKey: dailyKey);
            if (g.tier == diff.targetTier) return cand;
            if (best == null || g.tier > best.tier) best = cand;
          }
        }
      }
      if (tries >= attempts && best != null) return best;
      if (tries > attempts * 20) {
        // Extremely unlikely safety net: relax to the nearest valid level puzzle.
        if (best != null) return best;
      }
    }
  }

  static List<int>? _carve(List<int> solution, Difficulty diff, Random rng) {
    final grid = List<int>.of(solution);
    final target = diff.minClues + rng.nextInt(diff.maxClues - diff.minClues + 1);
    final symmetric = diff != Difficulty.expert;
    final order = List<int>.generate(symmetric ? 41 : 81, (i) => i)..shuffle(rng);
    var clues = 81;
    for (final i in order) {
      if (clues <= target) break;
      final cells = <int>[i];
      if (symmetric && i != 40) cells.add(80 - i);
      if (clues - cells.length < diff.minClues) {
        if (cells.length == 2) cells.removeLast();
        if (clues - 1 < diff.minClues) continue;
      }
      final saved = [for (final c in cells) grid[c]];
      for (final c in cells) {
        grid[c] = 0;
      }
      if (ExactSolver.hasUniqueSolution(grid)) {
        clues -= cells.length;
      } else {
        for (var k = 0; k < cells.length; k++) {
          grid[cells[k]] = saved[k];
        }
      }
    }
    return grid;
  }
}

/// Arguments for running the generator inside an isolate.
Map<String, dynamic> generateInIsolate(Map<String, dynamic> args) {
  final diff = Difficulty.byName(args['d'] as String);
  final seed = args['seed'] as int?;
  final rng = seed == null ? Random() : Random(seed);
  final p = Generator.generate(diff, rng, attempts: (args['attempts'] as int?) ?? 250, dailyKey: args['k'] as String?);
  return p.toJson();
}
