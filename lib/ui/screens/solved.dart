import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/app_state.dart';
import '../../data/models.dart';
import '../art.dart';
import '../coins.dart';
import '../theme.dart';
import '../widgets.dart';

/// Screen 7: the reward moment.
class SolvedScreen extends StatefulWidget {
  const SolvedScreen({super.key});

  @override
  State<SolvedScreen> createState() => _SolvedScreenState();
}

class _SolvedScreenState extends State<SolvedScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));
  int _starsShown = 0;
  final _coinsKey = GlobalKey();
  bool _flown = false;
  AppState? _app;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _animate());
  }

  Future<void> _animate() async {
    final app = AppScope.of(context);
    _app = app;
    final r = app.lastResult;
    if (r == null) return;
    if (app.settings.reduceMotion) {
      _c.value = 1;
      setState(() => _starsShown = 3);
      _flyCoins();
      return;
    }
    Future.delayed(const Duration(milliseconds: 1700), _flyCoins);
    _c.forward();
    for (var i = 1; i <= 3; i++) {
      await Future.delayed(const Duration(milliseconds: 320));
      if (!mounted) return;
      setState(() => _starsShown = i);
      if (i <= r.stars) app.sfx.star();
    }
  }

  /// Coins earned fly from the card into the wallet chip.
  void _flyCoins() {
    if (_flown || !mounted) return;
    _flown = true;
    final app = AppScope.of(context);
    final box = _coinsKey.currentContext?.findRenderObject() as RenderBox?;
    final from = box?.localToGlobal(box.size.center(Offset.zero));
    app.flyCoins(app.lastResult?.coins ?? 0, from: from);
  }

  @override
  void dispose() {
    if (!_flown) {
      final app = _app;
      if (app != null) Future.microtask(app.settleCoins);
    }
    _c.dispose();
    super.dispose();
  }

  Future<void> _share(SolveResult r) async {
    try {
      final bytes = await _shareCard(r);
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/sudoku_solved.png');
      await f.writeAsBytes(bytes);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(f.path, mimeType: 'image/png')],
          text: 'I solved a ${r.difficulty.label} Sudoku in ${formatTime(r.ms)} with ${r.stars} star(s)!',
        ),
      );
    } catch (_) {
      if (mounted) AppScope.of(context).showToast('Sharing is not available right now');
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final r = app.lastResult;
    if (r == null) return const SizedBox();
    return AppBackground(
      blue: true,
      child: Stack(
        children: [
          SafeArea(
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) {
                final t = _c.value;
                final pop = app.settings.reduceMotion ? 1.0 : Curves.elasticOut.transform((t * 1.6).clamp(0.0, 1.0));
                return LayoutBuilder(
                  builder: (context, box) {
                    final compact = box.maxHeight < 700;
                    return SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 8),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: box.maxHeight - 16),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Transform.scale(
                              scale: 0.4 + 0.6 * pop,
                              child: ExcludeSemantics(child: Trophy(size: compact ? 96 : 160)),
                            ),
                            Semantics(
                              header: true,
                              child: RibbonBanner(text: r.daily ? 'Daily Solved!' : 'Congratulations!'),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              r.daily ? "You solved today's Sudoku!" : 'You solved the Sudoku!',
                              textAlign: TextAlign.center,
                              style: nunito(compact ? 18 : 20, weight: 900, color: Colors.white),
                            ),
                            Text(
                              '${r.difficulty.label} level',
                              style: nunito(
                                compact ? 14 : 16,
                                weight: 800,
                                color: Colors.white.withValues(alpha: 0.85),
                              ),
                            ),
                            SizedBox(height: compact ? 8 : 14),
                            StarsRow(count: r.stars, visible: _starsShown, size: compact ? 36 : 50),
                            const SizedBox(height: 4),
                            Text(
                              StarRules.reason(level: r.difficulty, ms: r.ms, mistakes: r.mistakes),
                              textAlign: TextAlign.center,
                              style: nunito(
                                compact ? 13 : 15,
                                weight: 800,
                                color: Colors.white.withValues(alpha: 0.92),
                              ),
                            ),
                            SizedBox(height: compact ? 10 : 16),
                            _ResultCard(result: r, t: t, compact: compact, coinsKey: _coinsKey),
                            SizedBox(height: compact ? 12 : 24),
                            ChunkyButton(
                              label: 'Next Puzzle',
                              icon: Icons.arrow_forward_rounded,
                              color: Brand.green,
                              height: compact ? 50 : 58,
                              onTap: () => app.leaveSolved(app.nextPuzzle),
                            ),
                            SizedBox(height: compact ? 10 : 12),
                            Row(
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: ChunkyButton(
                                    label: 'Main Menu',
                                    icon: Icons.home_rounded,
                                    color: Brand.navy,
                                    height: 52,
                                    fontSize: 18,
                                    onTap: () => app.leaveSolved(app.goHome),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  flex: 2,
                                  child: ChunkyButton(
                                    label: 'Share',
                                    icon: Icons.share_rounded,
                                    color: Brand.orange,
                                    height: 52,
                                    fontSize: 18,
                                    onTap: () => _share(r),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          if (!app.settings.reduceMotion) const Positioned.fill(child: IgnorePointer(child: Confetti())),
          Positioned(top: MediaQuery.paddingOf(context).top + 10, right: 16, child: const CoinChip()),
        ],
      ),
    );
  }
}

/// White card: Time and Coins (score), plus mistakes / hints and a new-best tag.
class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.result, required this.t, required this.compact, required this.coinsKey});

  final GlobalKey coinsKey;

  final SolveResult result;
  final double t;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final r = result;
    const ink = Brand.ink, sub = Color(0xFF55617F);
    Widget cell(IconData icon, Color c, String label, String value, {Key? key}) => Expanded(
      child: Semantics(
        label: '$label $value',
        child: ExcludeSemantics(
          child: Column(
            key: key,
            children: [
              if (!compact)
                icon == Icons.monetization_on_rounded ? const GoldCoin(size: 30) : Icon(icon, color: c, size: 30),
              Text(label, style: nunito(13, weight: 900, color: sub, spacing: 0.5)),
              Text(value, style: nunito(compact ? 24 : 26, weight: 1000, color: ink)),
            ],
          ),
        ),
      ),
    );
    return Tile3D(
      face: Colors.white,
      lip: const Color(0xFFB9CBF5),
      depth: 6,
      radius: 22,
      gloss: false,
      padding: EdgeInsets.fromLTRB(12, compact ? 10 : 16, 12, compact ? 10 : 14),
      child: Column(
        children: [
          IntrinsicHeight(
            child: Row(
              children: [
                cell(
                  Icons.access_time_rounded,
                  Brand.header,
                  'TIME',
                  formatTime((r.ms * Curves.easeOut.transform(t)).round()),
                ),
                const VerticalDivider(color: Color(0xFFE1E7F5), thickness: 2),
                cell(Icons.monetization_on_rounded, Brand.gold, 'COINS', '+${(r.coins * t).round()}', key: coinsKey),
              ],
            ),
          ),
          Divider(color: const Color(0xFFE1E7F5), thickness: 2, height: compact ? 14 : 22),
          Semantics(
            liveRegion: true,
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 6,
              children: [
                Text('Mistakes ${r.mistakes}', style: nunito(14, weight: 800, color: sub)),
                Text('Hints ${r.hints}', style: nunito(14, weight: 800, color: sub)),
                if (r.newBest)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(color: Brand.orange, borderRadius: BorderRadius.circular(12)),
                    child: Text('New best!', style: nunito(14, weight: 900, color: Colors.white)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Draws a 1080 x 1080 share card (level, time, stars) entirely on-device.
Future<List<int>> _shareCard(SolveResult r) async {
  const s = 1080.0;
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  c.drawRect(
    const Rect.fromLTWH(0, 0, s, s),
    Paint()..shader = ui.Gradient.linear(Offset.zero, const Offset(0, s), [Brand.sudokuBlue, const Color(0xFF9DB2FF)]),
  );
  void text(String t, double size, double y, {Color color = Colors.white}) {
    final tp = TextPainter(
      text: TextSpan(
        text: t,
        style: nunito(size, weight: 900, color: color),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    )..layout(maxWidth: s - 80);
    tp.paint(c, Offset((s - tp.width) / 2, y));
  }

  text('SUDOKU', 120, 70);
  text('Daily Logic Puzzles', 44, 210, color: Colors.white.withValues(alpha: 0.9));
  final card = RRect.fromRectAndRadius(const Rect.fromLTWH(140, 320, 800, 600), const Radius.circular(60));
  c.drawRRect(card.shift(const Offset(0, 18)), Paint()..color = const Color(0xFF3050D8));
  c.drawRRect(card, Paint()..color = Colors.white);
  text(r.daily ? 'Daily ${r.difficulty.label} solved!' : '${r.difficulty.label} solved!', 64, 370, color: Brand.ink);
  // Stars.
  for (var i = 0; i < 3; i++) {
    final cx = 340.0 + i * 200, cy = 590.0;
    final path = Path();
    for (var k = 0; k < 10; k++) {
      final rad = k.isEven ? 85.0 : 38.0;
      final a = -3.14159 / 2 + k * 3.14159 / 5;
      final p = Offset(cx + rad * math.cos(a), cy + rad * math.sin(a));
      k == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    path.close();
    c.drawPath(path, Paint()..color = i < r.stars ? Brand.gold : const Color(0xFFE1E6F5));
  }
  text('Time ${formatTime(r.ms)}', 72, 720, color: Brand.digitBlue);
  text('Can you beat it?', 40, 830, color: const Color(0xFF55617F));
  final img = await rec.endRecording().toImage(s.toInt(), s.toInt());
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}
