import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku_game/engine/board.dart';
import 'package:sudoku_game/engine/exact_solver.dart';
import 'package:sudoku_game/engine/generator.dart';
import 'package:sudoku_game/engine/logic_solver.dart';

bool validSolution(List<int> s) {
  for (final u in Board.units) {
    if (u.map((c) => s[c]).toSet().length != 9 || u.any((c) => s[c] == 0)) return false;
  }
  return true;
}

void main() {
  test('random full grids are valid', () {
    final rng = Random(1);
    for (var i = 0; i < 200; i++) {
      expect(validSolution(ExactSolver.randomFullGrid(rng)), isTrue);
    }
  });

  test('known hard puzzle has one solution and solver finds it', () {
    const p = '800000000003600000070090200050007000000045700000100030001000068008500010090000400';
    final g = [for (final ch in p.split('')) int.parse(ch)];
    expect(ExactSolver.countSolutions(g), 1);
    expect(validSolution(ExactSolver.solve(g)!), isTrue);
    expect(ExactSolver.countSolutions(List.filled(81, 0)), 2);
  });

  for (final d in Difficulty.values) {
    test('generator ${d.label}', () {
      final rng = Random(42);
      final sw = Stopwatch()..start();
      final tiers = <int>[];
      const n = 6;
      for (var i = 0; i < n; i++) {
        final p = Generator.generate(d, rng);
        expect(p.clues, inInclusiveRange(d.minClues, d.maxClues));
        expect(ExactSolver.countSolutions(p.givens), 1);
        expect(validSolution(p.solution), isTrue);
        for (var c = 0; c < 81; c++) {
          if (p.givens[c] != 0) expect(p.givens[c], p.solution[c]);
        }
        final g = LogicSolver.grade(p.givens);
        expect(g.solved, isTrue);
        tiers.add(p.tier);
      }
      // ignore: avoid_print
      print('${d.label}: ${sw.elapsedMilliseconds ~/ n} ms/puzzle, tiers $tiers');
    }, timeout: const Timeout(Duration(minutes: 5)));
  }

  test('daily seed is deterministic', () {
    final a = Generator.generate(Difficulty.medium, Random(20261211), attempts: 60);
    final b = Generator.generate(Difficulty.medium, Random(20261211), attempts: 60);
    expect(a.givens, b.givens);
  });
}
