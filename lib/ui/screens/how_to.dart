import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../data/app_state.dart';
import '../../engine/board.dart';
import '../../engine/exact_solver.dart';
import '../../engine/generator.dart';
import '../board.dart';
import '../theme.dart';
import '../widgets.dart';
import 'menu.dart';

/// Screen 4: a 10-second visual explanation of the rules, over the dimmed menu.
class HowToScreen extends StatefulWidget {
  const HowToScreen({super.key});

  @override
  State<HowToScreen> createState() => _HowToScreenState();
}

class _HowToScreenState extends State<HowToScreen> {
  static const _rowC = Color(0xFFBFD0FF); // blue
  static const _colC = Color(0xFFB4EDD9); // green
  static const _boxC = Color(0xFFFFDDB8); // orange
  static final List<int> _grid = ExactSolver.randomFullGrid(Random(4));
  static final List<int> _example = [for (var i = 0; i < 81; i++) (i * 4 + i ~/ 9) % 3 == 0 ? 0 : _grid[i]];
  int _phase = 0;
  Timer? _t;

  // Guided mini puzzle: one missing digit in a row.
  static final List<int> _demoRow = _grid.sublist(36, 45);
  static const int _missing = 4;
  String _demoMsg = 'Which number is missing from this row? Tap it below.';
  bool _demoSolved = false;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(milliseconds: 1200), (_) {
      if (mounted) setState(() => _phase = (_phase + 1) % 3);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  void _tryDigit(AppState app, int d) {
    setState(() {
      if (d == _demoRow[_missing]) {
        _demoSolved = true;
        _demoMsg = 'Yes! Now the row has every number 1 - 9 exactly once.';
        app.sfx.chime();
      } else {
        _demoMsg = 'Not quite - $d is already in this row. Try another!';
        app.sfx.mistake();
      }
    });
  }

  Future<void> _gotIt(AppState app) async {
    app.markHowToSeen();
    if (app.howToStartsGame) {
      app.howToStartsGame = false;
      await app.startNewGame(Difficulty.beginner);
    } else {
      app.back();
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final ch = chromeOf(context);
    const focus = 40; // centre cell
    final hl = <int, Color>{};
    final units = [Board.row[focus], 9 + Board.col[focus], Board.boxUnit(focus)];
    final colors = [_rowC, _colC, _boxC];
    for (final c in Board.units[units[_phase]]) {
      hl[c] = colors[_phase];
    }
    final labels = [
      'every ROW has each digit once',
      'every COLUMN has each digit once',
      'every 3 x 3 BOX has each digit once',
    ];
    final dots = [Brand.sudokuBlue, Brand.success, Brand.hint];

    return Stack(
      children: [
        const Positioned.fill(child: MenuScreen(interactive: false)),
        Positioned.fill(child: ColoredBox(color: Colors.black.withValues(alpha: 0.45))),
        SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Panel(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      header: true,
                      child: Text('HOW TO PLAY', style: nunito(30, weight: 1000, color: Brand.sudokuBlue)),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: 230,
                      child: ExcludeSemantics(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 400),
                          child: MiniBoard(key: ValueKey(_phase), values: _example, highlight: hl),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text('Fill the grid with 1 - 9 so that', style: nunito(17, weight: 900, color: ch.ink)),
                    const SizedBox(height: 6),
                    for (var i = 0; i < 3; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 400),
                        margin: const EdgeInsets.symmetric(vertical: 2),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: _phase == i ? colors[i].withValues(alpha: 0.55) : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 14,
                              height: 14,
                              decoration: BoxDecoration(color: dots[i], shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(labels[i], style: nunito(15, weight: 800, color: ch.ink)),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 14),
                    Text('Try it!', style: nunito(18, weight: 900, color: Brand.hint)),
                    const SizedBox(height: 6),
                    _DemoRow(row: _demoRow, missing: _missing, solved: _demoSolved),
                    const SizedBox(height: 8),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        _demoMsg,
                        textAlign: TextAlign.center,
                        style: nunito(14, weight: 700, color: _demoSolved ? Brand.success : ch.sub),
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (!_demoSolved)
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 4,
                        runSpacing: 8,
                        children: [
                          for (var d = 1; d <= 9; d++)
                            SizedBox(
                              width: 31,
                              child: Tile3D(
                                face: Brand.sudokuBlue,
                                depth: 4,
                                radius: 9,
                                onTap: () => _tryDigit(app, d),
                                semanticLabel: 'Try $d',
                                child: SizedBox(
                                  height: 38,
                                  child: Center(
                                    child: Text('$d', style: nunito(20, weight: 900, color: Colors.white)),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    const SizedBox(height: 18),
                    ChunkyButton(label: 'GOT IT!', color: Brand.sudokuBlue, height: 58, onTap: () => _gotIt(app)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _DemoRow extends StatelessWidget {
  const _DemoRow({required this.row, required this.missing, required this.solved});

  final List<int> row;
  final int missing;
  final bool solved;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Example row: ${[for (var i = 0; i < 9; i++) i == missing && !solved ? 'empty' : '${row[i]}'].join(', ')}',
      child: ExcludeSemantics(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 9; i++)
                Container(
                  width: 29,
                  height: 32,
                  margin: EdgeInsets.only(right: i % 3 == 2 ? 5 : 2),
                  decoration: BoxDecoration(
                    color: i == missing ? (solved ? const Color(0xFFC9F2E3) : const Color(0xFFFFEBD6)) : Colors.white,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFFC9D5FF), width: 1.5),
                    boxShadow: const [BoxShadow(color: Color(0xFFC9D5FF), offset: Offset(0, 2))],
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    i == missing && !solved ? '?' : '${row[i]}',
                    style: nunito(
                      18,
                      weight: 900,
                      color: i == missing ? (solved ? Brand.digitBlue : Brand.hint) : Brand.ink,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
