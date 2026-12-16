/// Static geometry of a 9 x 9 Sudoku grid. Cells are indexed 0..80 row by row.
class Board {
  Board._();

  static final List<int> row = List.generate(81, (i) => i ~/ 9);
  static final List<int> col = List.generate(81, (i) => i % 9);
  static final List<int> box = List.generate(81, (i) => (i ~/ 27) * 3 + (i % 9) ~/ 3);

  /// 27 units: rows 0..8, columns 9..17, boxes 18..26.
  static final List<List<int>> units = List.generate(27, (u) {
    if (u < 9) return List.generate(9, (k) => u * 9 + k);
    if (u < 18) return List.generate(9, (k) => k * 9 + (u - 9));
    final b = u - 18;
    final r0 = (b ~/ 3) * 3;
    final c0 = (b % 3) * 3;
    return List.generate(9, (k) => (r0 + k ~/ 3) * 9 + c0 + k % 3);
  });

  static final List<List<int>> peers = List.generate(
    81,
    (c) => [
      for (var o = 0; o < 81; o++)
        if (sees(o, c)) o,
    ],
  );

  static bool sees(int a, int b) => a != b && (row[a] == row[b] || col[a] == col[b] || box[a] == box[b]);

  static int bit(int d) => 1 << (d - 1);

  static List<int> digits(int mask) => [
    for (var d = 1; d <= 9; d++)
      if (mask & (1 << (d - 1)) != 0) d,
  ];

  static int popCount(int m) {
    var c = 0;
    while (m != 0) {
      m &= m - 1;
      c++;
    }
    return c;
  }

  static int firstDigit(int mask) {
    for (var d = 1; d <= 9; d++) {
      if (mask & (1 << (d - 1)) != 0) return d;
    }
    return 0;
  }

  static const boxNames = [
    'top-left',
    'top-middle',
    'top-right',
    'middle-left',
    'center',
    'middle-right',
    'bottom-left',
    'bottom-middle',
    'bottom-right',
  ];

  static String unitName(int u) {
    if (u < 9) return 'row ${u + 1}';
    if (u < 18) return 'column ${u - 8}';
    return '${boxNames[u - 18]} box';
  }

  static String unitKind(int u) => u < 9 ? 'row' : (u < 18 ? 'column' : 'box');

  static int boxUnit(int cell) => 18 + box[cell];
}
