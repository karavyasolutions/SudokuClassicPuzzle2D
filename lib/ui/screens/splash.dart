import 'dart:math';

import 'package:flutter/material.dart';

import '../../data/app_state.dart';
import '../../engine/exact_solver.dart';
import '../theme.dart';
import '../widgets.dart';

/// Screen 1: branding + loading (under 2.5 s).
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1700));
  static final List<int> _grid = ExactSolver.randomFullGrid(Random(2026));
  static final Set<int> _shown = {
    for (var i = 0; i < 81; i++)
      if ((i * 7 + i ~/ 9) % 3 != 0) i,
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    final app = AppScope.of(context);
    final started = DateTime.now();
    _c.forward();
    await app.load();
    await app.sfx.init();
    if (app.settings.music) app.sfx.startMusic();
    final spent = DateTime.now().difference(started).inMilliseconds;
    final minMs = app.settings.reduceMotion ? 1200 : 1900;
    if (spent < minMs) await Future.delayed(Duration(milliseconds: minMs - spent));
    if (mounted) app.goHome();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return AppBackground(
      blue: true,
      child: SafeArea(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = _c.value;
            return Column(
              children: [
                const Spacer(flex: 3),
                SizedBox(
                  width: 250,
                  height: 250,
                  child: _WaveBoard(grid: _grid, shown: _shown, t: app.settings.reduceMotion ? 1 : t),
                ),
                const SizedBox(height: 34),
                const OutlinedTitle(text: 'SUDOKU', size: 64),
                const SizedBox(height: 6),
                Text('DAILY LOGIC PUZZLES', style: nunito(16, weight: 900, color: Colors.white, spacing: 3)),
                const Spacer(flex: 3),
                Semantics(
                  label: 'Loading',
                  child: Container(
                    width: 220,
                    height: 12,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: Curves.easeInOut.transform(t).clamp(0.05, 1.0),
                      child: Container(
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 48),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Mini board whose digits scale in (0.8 -> 1.0) in a diagonal wave.
class _WaveBoard extends StatelessWidget {
  const _WaveBoard({required this.grid, required this.shown, required this.t});

  final List<int> grid;
  final Set<int> shown;
  final double t;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final s = box.maxWidth;
        const pad = 6.0, boxGap = 5.0, gap = 2.0;
        final cell = (s - 2 * pad - 2 * boxGap - 6 * gap) / 9;
        double pos(int k) => pad + k * (cell + gap) + (k ~/ 3) * (boxGap - gap);
        return Tile3D(
          face: Brand.ink,
          lip: const Color(0xFF141D33),
          depth: 6,
          radius: 16,
          gloss: false,
          child: SizedBox(
            width: s,
            height: s - 6,
            child: Stack(
              children: [
                for (var b = 0; b < 9; b++)
                  Positioned(
                    left: pos((b % 3) * 3) - gap,
                    top: pos((b ~/ 3) * 3) - gap,
                    width: 3 * cell + 4 * gap,
                    height: 3 * cell + 4 * gap,
                    child: DecoratedBox(
                      decoration: BoxDecoration(color: const Color(0xFFC9D5FF), borderRadius: BorderRadius.circular(7)),
                    ),
                  ),
                for (var i = 0; i < 81; i++)
                  Positioned(
                    left: pos(i % 9),
                    top: pos(i ~/ 9),
                    width: cell,
                    height: cell,
                    child: Builder(
                      builder: (context) {
                        final delay = ((i ~/ 9) + (i % 9)) / 16 * 0.6;
                        final local = ((t - delay) / 0.35).clamp(0.0, 1.0);
                        return Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(5),
                            boxShadow: const [BoxShadow(color: Color(0xFFB3C1EA), offset: Offset(0, 2))],
                          ),
                          alignment: Alignment.center,
                          child: shown.contains(i)
                              ? Opacity(
                                  opacity: local,
                                  child: Transform.scale(
                                    scale: 0.8 + 0.2 * Curves.easeOutBack.transform(local),
                                    child: Text(
                                      '${grid[i]}',
                                      style: nunito(cell * 0.62, weight: 900, color: Brand.ink, height: 1),
                                    ),
                                  ),
                                )
                              : null,
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// White title with a deep-blue outline and chunky drop.
class OutlinedTitle extends StatelessWidget {
  const OutlinedTitle({
    super.key,
    required this.text,
    this.size = 56,
    this.fill = Colors.white,
    this.outline = Brand.digitBlue,
  });

  final String text;
  final double size;
  final Color fill;
  final Color outline;

  @override
  Widget build(BuildContext context) {
    final base = nunito(size, weight: 1000, spacing: 2, height: 1.0);
    return Semantics(
      header: true,
      label: text,
      child: ExcludeSemantics(
        child: Stack(
          children: [
            Transform.translate(
              offset: Offset(0, size * 0.07),
              child: Text(
                text,
                style: base.copyWith(
                  foreground: Paint()
                    ..style = PaintingStyle.stroke
                    ..strokeWidth = size * 0.16
                    ..strokeJoin = StrokeJoin.round
                    ..color = Brand.darker(outline, 0.15),
                ),
              ),
            ),
            Text(
              text,
              style: base.copyWith(
                foreground: Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = size * 0.16
                  ..strokeJoin = StrokeJoin.round
                  ..color = outline,
              ),
            ),
            Text(text, style: base.copyWith(color: fill)),
          ],
        ),
      ),
    );
  }
}
