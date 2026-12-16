import 'dart:math';

import 'board.dart';

/// Fast bitmask backtracking solver. Proves a puzzle has exactly one solution
/// and builds random complete grids.
class ExactSolver {
  final List<int> _g;
  final Random? _rng;
  final _rows = List<int>.filled(9, 0);
  final _cols = List<int>.filled(9, 0);
  final _boxes = List<int>.filled(9, 0);
  int _count = 0;
  int _limit = 2;
  List<int>? _first;
  bool _valid = true;

  ExactSolver._(List<int> grid, this._rng) : _g = List<int>.of(grid) {
    for (var i = 0; i < 81; i++) {
      final d = _g[i];
      if (d == 0) continue;
      final b = Board.bit(d);
      final r = Board.row[i], c = Board.col[i], x = Board.box[i];
      if (_rows[r] & b != 0 || _cols[c] & b != 0 || _boxes[x] & b != 0) _valid = false;
      _rows[r] |= b;
      _cols[c] |= b;
      _boxes[x] |= b;
    }
  }

  void _search() {
    if (_count >= _limit) return;
    var best = -1, bestMask = 0, bestCount = 10;
    for (var i = 0; i < 81; i++) {
      if (_g[i] != 0) continue;
      final m = ~(_rows[Board.row[i]] | _cols[Board.col[i]] | _boxes[Board.box[i]]) & 0x1FF;
      final n = Board.popCount(m);
      if (n < bestCount) {
        best = i;
        bestMask = m;
        bestCount = n;
        if (n <= 1) break;
      }
    }
    if (best == -1) {
      _count++;
      _first ??= List<int>.of(_g);
      return;
    }
    if (bestCount == 0) return;
    final r = Board.row[best], c = Board.col[best], x = Board.box[best];
    final ds = Board.digits(bestMask);
    if (_rng != null) ds.shuffle(_rng);
    for (final d in ds) {
      final b = Board.bit(d);
      _g[best] = d;
      _rows[r] |= b;
      _cols[c] |= b;
      _boxes[x] |= b;
      _search();
      _rows[r] &= ~b;
      _cols[c] &= ~b;
      _boxes[x] &= ~b;
      _g[best] = 0;
      if (_count >= _limit) return;
    }
  }

  /// Number of solutions, stopping once [limit] is reached.
  static int countSolutions(List<int> grid, {int limit = 2}) {
    final s = ExactSolver._(grid, null);
    if (!s._valid) return 0;
    s._limit = limit;
    s._search();
    return s._count;
  }

  static bool hasUniqueSolution(List<int> grid) => countSolutions(grid) == 1;

  static List<int>? solve(List<int> grid) {
    final s = ExactSolver._(grid, null);
    if (!s._valid) return null;
    s._limit = 1;
    s._search();
    return s._first;
  }

  static List<int> randomFullGrid(Random rng) {
    final s = ExactSolver._(List<int>.filled(81, 0), rng);
    s._limit = 1;
    s._search();
    return s._first!;
  }
}
