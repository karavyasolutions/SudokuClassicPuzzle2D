import 'board.dart';

/// Human-style solving techniques, grouped into difficulty tiers
/// (PDF section 3: Beginner/Easy = singles, Medium = pairs/pointing/box-line,
/// Hard = hidden subsets/X-Wing/colouring, Expert = Swordfish/XY-Wing/chains).
enum Tech {
  hiddenSingle(1, 'Hidden single'),
  nakedSingle(1, 'Naked single'),
  pointing(3, 'Pointing pair'),
  boxLine(3, 'Box-line reduction'),
  nakedPair(3, 'Naked pair'),
  nakedTriple(3, 'Naked triple'),
  hiddenPair(4, 'Hidden pair'),
  hiddenTriple(4, 'Hidden triple'),
  xWing(4, 'X-Wing'),
  simpleColouring(4, 'Simple colouring'),
  swordfish(5, 'Swordfish'),
  xyWing(5, 'XY-Wing'),
  xyzWing(5, 'XYZ-Wing');

  const Tech(this.tier, this.label);
  final int tier;
  final String label;
}

class SolveStep {
  SolveStep(this.tech, {this.cell = -1, this.digit = 0, this.elims = const [], this.unit = -1});
  final Tech tech;
  final int cell;
  final int digit;

  /// Eliminations encoded as cell * 10 + digit.
  final List<int> elims;
  final int unit;

  bool get isPlacement => cell >= 0;
}

class Grade {
  const Grade(this.solved, this.tier, this.techs);
  final bool solved;
  final int tier;
  final Set<Tech> techs;
}

List<List<T>> combinations<T>(List<T> items, int k) {
  final out = <List<T>>[];
  void rec(int start, List<T> cur) {
    if (cur.length == k) {
      out.add(List<T>.of(cur));
      return;
    }
    for (var i = start; i < items.length; i++) {
      cur.add(items[i]);
      rec(i + 1, cur);
      cur.removeLast();
    }
  }

  rec(0, []);
  return out;
}

class LogicSolver {
  LogicSolver(List<int> values) : v = List<int>.of(values), cand = List<int>.filled(81, 0) {
    for (var i = 0; i < 81; i++) {
      if (v[i] != 0) continue;
      var used = 0;
      for (final p in Board.peers[i]) {
        if (v[p] != 0) used |= Board.bit(v[p]);
      }
      cand[i] = ~used & 0x1FF;
    }
  }

  final List<int> v;
  final List<int> cand;

  bool get solved => !v.contains(0);

  bool get broken {
    for (var i = 0; i < 81; i++) {
      if (v[i] == 0 && cand[i] == 0) return true;
    }
    return false;
  }

  void place(int cell, int d) {
    v[cell] = d;
    cand[cell] = 0;
    final b = ~Board.bit(d);
    for (final p in Board.peers[cell]) {
      cand[p] &= b;
    }
  }

  void apply(SolveStep s) {
    if (s.isPlacement) {
      place(s.cell, s.digit);
    } else {
      for (final e in s.elims) {
        cand[e ~/ 10] &= ~Board.bit(e % 10);
      }
    }
  }

  /// Hidden single in a box first (easiest for kids), then row/column, then naked single.
  SolveStep? findSingle() {
    for (final order in const [
      [18, 27],
      [0, 18],
    ]) {
      for (var u = order[0]; u < order[1]; u++) {
        for (var d = 1; d <= 9; d++) {
          final b = Board.bit(d);
          var found = -1, n = 0;
          for (final c in Board.units[u]) {
            if (cand[c] & b != 0) {
              n++;
              found = c;
            }
          }
          if (n == 1) return SolveStep(Tech.hiddenSingle, cell: found, digit: d, unit: u);
        }
      }
    }
    for (var i = 0; i < 81; i++) {
      if (v[i] == 0 && Board.popCount(cand[i]) == 1) {
        return SolveStep(Tech.nakedSingle, cell: i, digit: Board.firstDigit(cand[i]), unit: Board.boxUnit(i));
      }
    }
    return null;
  }

  SolveStep? nextStep({int maxTier = 5}) {
    final s = findSingle();
    if (s != null) return s;
    if (maxTier < 3) return null;
    return _pointing() ??
        _boxLine() ??
        _nakedSubset(2) ??
        _nakedSubset(3) ??
        (maxTier >= 4 ? (_hiddenSubset(2) ?? _hiddenSubset(3) ?? _fish(2) ?? _colouring()) : null) ??
        (maxTier >= 5 ? (_fish(3) ?? _xyWing() ?? _xyzWing()) : null);
  }

  // ---------------------------------------------------------------- techniques

  SolveStep? _pointing() {
    for (var bx = 0; bx < 9; bx++) {
      final u = 18 + bx;
      for (var d = 1; d <= 9; d++) {
        final b = Board.bit(d);
        final cells = [
          for (final c in Board.units[u])
            if (cand[c] & b != 0) c,
        ];
        if (cells.length < 2) continue;
        final r = Board.row[cells.first];
        final cl = Board.col[cells.first];
        List<int>? line;
        if (cells.every((c) => Board.row[c] == r)) line = Board.units[r];
        if (cells.every((c) => Board.col[c] == cl)) line = Board.units[9 + cl];
        if (line == null) continue;
        final el = [
          for (final c in line)
            if (Board.box[c] != bx && cand[c] & b != 0) c * 10 + d,
        ];
        if (el.isNotEmpty) return SolveStep(Tech.pointing, elims: el, unit: u);
      }
    }
    return null;
  }

  SolveStep? _boxLine() {
    for (var u = 0; u < 18; u++) {
      for (var d = 1; d <= 9; d++) {
        final b = Board.bit(d);
        final cells = [
          for (final c in Board.units[u])
            if (cand[c] & b != 0) c,
        ];
        if (cells.length < 2) continue;
        final bx = Board.box[cells.first];
        if (!cells.every((c) => Board.box[c] == bx)) continue;
        final el = [
          for (final c in Board.units[18 + bx])
            if (!Board.units[u].contains(c) && cand[c] & b != 0) c * 10 + d,
        ];
        if (el.isNotEmpty) return SolveStep(Tech.boxLine, elims: el, unit: u);
      }
    }
    return null;
  }

  SolveStep? _nakedSubset(int n) {
    for (var u = 0; u < 27; u++) {
      final empties = [
        for (final c in Board.units[u])
          if (v[c] == 0 && Board.popCount(cand[c]) >= 2 && Board.popCount(cand[c]) <= n) c,
      ];
      if (empties.length < n) continue;
      for (final combo in combinations(empties, n)) {
        var union = 0;
        for (final c in combo) {
          union |= cand[c];
        }
        if (Board.popCount(union) != n) continue;
        final el = <int>[];
        for (final c in Board.units[u]) {
          if (combo.contains(c) || v[c] != 0) continue;
          final hit = cand[c] & union;
          for (final d in Board.digits(hit)) {
            el.add(c * 10 + d);
          }
        }
        if (el.isNotEmpty) {
          return SolveStep(n == 2 ? Tech.nakedPair : Tech.nakedTriple, elims: el, unit: u);
        }
      }
    }
    return null;
  }

  SolveStep? _hiddenSubset(int n) {
    for (var u = 0; u < 27; u++) {
      final ds = <int>[];
      for (var d = 1; d <= 9; d++) {
        final cnt = Board.units[u].where((c) => cand[c] & Board.bit(d) != 0).length;
        if (cnt >= 2 && cnt <= n) ds.add(d);
      }
      if (ds.length < n) continue;
      for (final combo in combinations(ds, n)) {
        var mask = 0;
        for (final d in combo) {
          mask |= Board.bit(d);
        }
        final cells = [
          for (final c in Board.units[u])
            if (cand[c] & mask != 0) c,
        ];
        if (cells.length != n) continue;
        final el = <int>[];
        for (final c in cells) {
          for (final d in Board.digits(cand[c] & ~mask)) {
            el.add(c * 10 + d);
          }
        }
        if (el.isNotEmpty) {
          return SolveStep(n == 2 ? Tech.hiddenPair : Tech.hiddenTriple, elims: el, unit: u);
        }
      }
    }
    return null;
  }

  /// X-Wing (n = 2) and Swordfish (n = 3), row- and column-based.
  SolveStep? _fish(int n) {
    for (var d = 1; d <= 9; d++) {
      final b = Board.bit(d);
      for (final byRow in const [true, false]) {
        final lines = <int>[];
        final pos = <int, int>{};
        for (var l = 0; l < 9; l++) {
          var m = 0;
          for (var k = 0; k < 9; k++) {
            final c = byRow ? l * 9 + k : k * 9 + l;
            if (cand[c] & b != 0) m |= 1 << k;
          }
          final cnt = Board.popCount(m);
          if (cnt >= 2 && cnt <= n) {
            lines.add(l);
            pos[l] = m;
          }
        }
        if (lines.length < n) continue;
        for (final combo in combinations(lines, n)) {
          var union = 0;
          for (final l in combo) {
            union |= pos[l]!;
          }
          if (Board.popCount(union) != n) continue;
          final el = <int>[];
          for (var k = 0; k < 9; k++) {
            if (union & (1 << k) == 0) continue;
            for (var l = 0; l < 9; l++) {
              if (combo.contains(l)) continue;
              final c = byRow ? l * 9 + k : k * 9 + l;
              if (cand[c] & b != 0) el.add(c * 10 + d);
            }
          }
          if (el.isNotEmpty) {
            return SolveStep(
              n == 2 ? Tech.xWing : Tech.swordfish,
              elims: el,
              unit: byRow ? combo.first : 9 + combo.first,
            );
          }
        }
      }
    }
    return null;
  }

  SolveStep? _colouring() {
    for (var d = 1; d <= 9; d++) {
      final b = Board.bit(d);
      final adj = <int, List<int>>{};
      for (var u = 0; u < 27; u++) {
        final cells = [
          for (final c in Board.units[u])
            if (cand[c] & b != 0) c,
        ];
        if (cells.length == 2) {
          adj.putIfAbsent(cells[0], () => []).add(cells[1]);
          adj.putIfAbsent(cells[1], () => []).add(cells[0]);
        }
      }
      final colour = <int, int>{};
      for (final start in adj.keys) {
        if (colour.containsKey(start)) continue;
        final comp = <int>[start];
        colour[start] = 0;
        for (var i = 0; i < comp.length; i++) {
          for (final nb in adj[comp[i]]!) {
            if (!colour.containsKey(nb)) {
              colour[nb] = 1 - colour[comp[i]]!;
              comp.add(nb);
            }
          }
        }
        if (comp.length < 3) continue;
        final a = comp.where((c) => colour[c] == 0).toList();
        final z = comp.where((c) => colour[c] == 1).toList();
        // Colour wrap: two cells of one colour see each other -> that colour is false.
        for (final group in [a, z]) {
          var clash = false;
          for (var i = 0; i < group.length && !clash; i++) {
            for (var j = i + 1; j < group.length; j++) {
              if (Board.sees(group[i], group[j])) {
                clash = true;
                break;
              }
            }
          }
          if (clash) {
            return SolveStep(
              Tech.simpleColouring,
              elims: [for (final c in group) c * 10 + d],
              unit: Board.boxUnit(group.first),
            );
          }
        }
        // Colour trap: a cell seeing both colours cannot hold d.
        final el = <int>[];
        for (var c = 0; c < 81; c++) {
          if (cand[c] & b == 0 || colour.containsKey(c) && comp.contains(c)) continue;
          if (a.any((x) => Board.sees(x, c)) && z.any((x) => Board.sees(x, c))) el.add(c * 10 + d);
        }
        if (el.isNotEmpty) {
          return SolveStep(Tech.simpleColouring, elims: el, unit: Board.boxUnit(el.first ~/ 10));
        }
      }
    }
    return null;
  }

  SolveStep? _xyWing() {
    for (var p = 0; p < 81; p++) {
      if (Board.popCount(cand[p]) != 2) continue;
      final wings = [
        for (final q in Board.peers[p])
          if (Board.popCount(cand[q]) == 2 && Board.popCount(cand[q] & cand[p]) == 1) q,
      ];
      for (var i = 0; i < wings.length; i++) {
        for (var j = i + 1; j < wings.length; j++) {
          final w1 = wings[i], w2 = wings[j];
          final s1 = cand[w1] & cand[p], s2 = cand[w2] & cand[p];
          if (s1 == s2) continue;
          final z = cand[w1] & cand[w2] & ~cand[p];
          if (Board.popCount(z) != 1) continue;
          final d = Board.firstDigit(z);
          final el = <int>[];
          for (var c = 0; c < 81; c++) {
            if (c == p || c == w1 || c == w2) continue;
            if (cand[c] & z != 0 && Board.sees(c, w1) && Board.sees(c, w2)) el.add(c * 10 + d);
          }
          if (el.isNotEmpty) return SolveStep(Tech.xyWing, elims: el, unit: Board.boxUnit(p));
        }
      }
    }
    return null;
  }

  SolveStep? _xyzWing() {
    for (var p = 0; p < 81; p++) {
      if (Board.popCount(cand[p]) != 3) continue;
      final wings = [
        for (final q in Board.peers[p])
          if (Board.popCount(cand[q]) == 2 && (cand[q] & ~cand[p]) == 0) q,
      ];
      for (var i = 0; i < wings.length; i++) {
        for (var j = i + 1; j < wings.length; j++) {
          final w1 = wings[i], w2 = wings[j];
          if (cand[w1] == cand[w2] || (cand[w1] | cand[w2]) != cand[p]) continue;
          final z = cand[w1] & cand[w2];
          if (Board.popCount(z) != 1) continue;
          final d = Board.firstDigit(z);
          final el = <int>[];
          for (var c = 0; c < 81; c++) {
            if (c == p || c == w1 || c == w2) continue;
            if (cand[c] & z != 0 && Board.sees(c, p) && Board.sees(c, w1) && Board.sees(c, w2)) {
              el.add(c * 10 + d);
            }
          }
          if (el.isNotEmpty) return SolveStep(Tech.xyzWing, elims: el, unit: Board.boxUnit(p));
        }
      }
    }
    return null;
  }

  /// Solve as far as logic allows and report the hardest tier needed.
  static Grade grade(List<int> puzzle, {int maxTier = 5}) {
    final s = LogicSolver(puzzle);
    var tier = 0;
    final techs = <Tech>{};
    for (var guard = 0; guard < 2000; guard++) {
      if (s.solved) return Grade(true, tier == 0 ? 1 : tier, techs);
      if (s.broken) return Grade(false, tier, techs);
      final step = s.nextStep(maxTier: maxTier);
      if (step == null) return Grade(false, tier, techs);
      techs.add(step.tech);
      if (step.tech.tier > tier) tier = step.tech.tier;
      s.apply(step);
    }
    return Grade(false, tier, techs);
  }
}
