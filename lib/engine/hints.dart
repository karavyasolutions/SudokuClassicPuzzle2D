import 'board.dart';
import 'logic_solver.dart';

/// A teaching hint in three taps (PDF section 3):
///  1. highlight the area,  2. highlight the cell and explain,  3. fill the digit.
class Hint {
  Hint({
    required this.cell,
    required this.digit,
    required this.areaCells,
    required this.areaText,
    required this.cellText,
    this.fixesMistake = false,
  });

  final int cell;
  final int digit;
  final List<int> areaCells;
  final String areaText;
  final String cellText;
  final bool fixesMistake;

  Map<String, dynamic> toJson() => {
    'c': cell,
    'd': digit,
    'a': areaCells,
    'at': areaText,
    'ct': cellText,
    'm': fixesMistake,
  };

  factory Hint.fromJson(Map<String, dynamic> j) => Hint(
    cell: j['c'] as int,
    digit: j['d'] as int,
    areaCells: (j['a'] as List).cast<int>(),
    areaText: j['at'] as String,
    cellText: j['ct'] as String,
    fixesMistake: j['m'] as bool? ?? false,
  );
}

class HintFinder {
  HintFinder._();

  static Hint find(List<int> values, List<int> solution) {
    // 1. Wrong digits are fixed first, gently.
    for (var i = 0; i < 81; i++) {
      if (values[i] != 0 && values[i] != solution[i]) {
        final u = Board.boxUnit(i);
        return Hint(
          cell: i,
          digit: solution[i],
          areaCells: Board.units[u],
          areaText: 'Something in the ${Board.unitName(u)} needs another look.',
          cellText:
              'This ${values[i]} doesn\'t fit here. Check its row, column and box again - '
              'the right number is waiting!',
          fixesMistake: true,
        );
      }
    }

    final s = LogicSolver(values);
    var single = s.findSingle();
    final helpers = <Tech>[];
    var guard = 0;
    while (single == null && guard++ < 300) {
      final step = s.nextStep();
      if (step == null) break;
      helpers.add(step.tech);
      s.apply(step);
      single = s.findSingle();
    }

    if (single != null && solution[single.cell] == single.digit) {
      final d = single.digit;
      final u = single.unit;
      final kind = Board.unitKind(u);
      if (helpers.isNotEmpty) {
        final trick = helpers.firstWhere((t) => t.tier > 1, orElse: () => helpers.first).label;
        final bu = Board.boxUnit(single.cell);
        return Hint(
          cell: single.cell,
          digit: d,
          areaCells: Board.units[bu],
          areaText: 'Tricky spot! Look closely at the ${Board.unitName(bu)}.',
          cellText:
              'A clever trick called "$trick" rules out the other numbers. '
              'After that, only $d can go in this cell.',
        );
      }
      if (single.tech == Tech.hiddenSingle) {
        return Hint(
          cell: single.cell,
          digit: d,
          areaCells: Board.units[u],
          areaText: 'Look at the ${Board.unitName(u)}. One number has only one home there!',
          cellText:
              'Only one cell in this $kind can hold a $d. '
              'Every other empty spot already sees a $d in its row, column or box.',
        );
      }
      final bu = Board.boxUnit(single.cell);
      return Hint(
        cell: single.cell,
        digit: d,
        areaCells: Board.units[bu],
        areaText: 'Look at the ${Board.unitName(bu)}. One cell is almost surrounded!',
        cellText:
            'This cell can only be $d. All the other numbers 1 - 9 already appear '
            'in its row, column or box.',
      );
    }

    // Fallback: reveal the emptiest cell.
    var best = -1;
    var bestN = 10;
    for (var i = 0; i < 81; i++) {
      if (values[i] == 0) {
        final n = Board.popCount(s.cand[i]);
        if (n < bestN) {
          bestN = n;
          best = i;
        }
      }
    }
    final bu = Board.boxUnit(best);
    return Hint(
      cell: best,
      digit: solution[best],
      areaCells: Board.units[bu],
      areaText: 'Look at the ${Board.unitName(bu)}.',
      cellText: 'This cell has the fewest choices left. The answer is ${solution[best]}.',
    );
  }
}
