import 'package:flutter/material.dart';

import '../../data/app_state.dart';
import '../../data/models.dart';
import '../../engine/generator.dart';
import '../theme.dart';
import '../widgets.dart';

/// Screen 9: progress and best times.
class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> with SingleTickerProviderStateMixin {
  bool _month = false;
  late final AnimationController _grow = AnimationController(vsync: this, duration: const Duration(milliseconds: 400))
    ..forward();

  @override
  void dispose() {
    _grow.dispose();
    super.dispose();
  }

  void _tab(bool month) {
    if (_month == month) return;
    setState(() => _month = month);
    _grow.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final ch = chromeOf(context);
    final played = app.played(thisMonth: _month);
    final won = app.won(thisMonth: _month);
    final rate = played == 0 ? 0 : (won * 100 / played).round();
    final avg = app.averageTime(thisMonth: _month);
    final bests = {for (final d in Difficulty.values) d: app.bestTime(d, thisMonth: _month)};
    final maxBest = bests.values.whereType<int>().fold<int>(1, (a, b) => b > a ? b : a);
    if (app.settings.reduceMotion) _grow.value = 1;

    return AppBackground(
      digits: false,
      child: SafeArea(
        child: Column(
          children: [
            const TitleBar(title: 'STATISTICS'),
            Expanded(
              child: AnimatedBuilder(
                animation: _grow,
                builder: (context, _) {
                  final t = Curves.easeOut.transform(_grow.value);
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(18, 6, 18, 20),
                    children: [
                      Row(
                        children: [
                          _Tab(label: 'All time', active: !_month, onTap: () => _tab(false)),
                          const SizedBox(width: 10),
                          _Tab(label: 'This month', active: _month, onTap: () => _tab(true)),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          _Summary(value: '${(played * t).round()}', label: 'Played'),
                          const SizedBox(width: 10),
                          _Summary(value: '${(rate * t).round()}%', label: 'Win rate'),
                          const SizedBox(width: 10),
                          _Summary(value: '${(app.bestStreak * t).round()}', label: 'Best streak'),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Panel(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Best time by level', style: nunito(18, weight: 900, color: ch.ink)),
                            const SizedBox(height: 12),
                            SizedBox(
                              height: 200,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  for (final d in Difficulty.values)
                                    Expanded(
                                      child: Semantics(
                                        label:
                                            '${d.label} best time ${bests[d] == null ? 'none yet' : formatTime(bests[d]!)}',
                                        child: ExcludeSemantics(
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 5),
                                            child: Column(
                                              mainAxisAlignment: MainAxisAlignment.end,
                                              children: [
                                                Text(
                                                  bests[d] == null ? '--:--' : formatTime(bests[d]!),
                                                  style: nunito(11, weight: 900, color: ch.ink),
                                                ),
                                                const SizedBox(height: 4),
                                                Container(
                                                  height: bests[d] == null ? 6 : (20 + 130 * bests[d]! / maxBest) * t,
                                                  decoration: BoxDecoration(
                                                    color: bests[d] == null
                                                        ? ch.sub.withValues(alpha: 0.2)
                                                        : Brand.level(d),
                                                    borderRadius: BorderRadius.circular(8),
                                                    boxShadow: [
                                                      BoxShadow(
                                                        color: Brand.darker(
                                                          Brand.level(d),
                                                          0.15,
                                                        ).withValues(alpha: bests[d] == null ? 0 : 1),
                                                        offset: const Offset(0, 4),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                const SizedBox(height: 8),
                                                Text(
                                                  const ['Beg', 'Easy', 'Med', 'Hard', 'Exp'][d.index],
                                                  style: nunito(12, weight: 800, color: ch.sub),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Panel(
                        child: Column(
                          children: [
                            _Line(label: 'Average time', value: avg == null ? '--:--' : formatTime(avg)),
                            const SizedBox(height: 10),
                            _Line(
                              label: 'No-hint wins',
                              value: '${(app.noHintWins(thisMonth: _month) * t).round()}',
                            ),
                            const SizedBox(height: 10),
                            _Line(label: 'Puzzles solved', value: '$won'),
                            const SizedBox(height: 10),
                            _Line(label: 'Coins', value: '${app.coins}'),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.label, required this.active, required this.onTap});

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ch = chromeOf(context);
    return Expanded(
      child: Tile3D(
        face: active ? Brand.sudokuBlue : ch.card,
        lip: active ? Brand.digitBlue : ch.cardLip,
        depth: 4,
        radius: 14,
        onTap: onTap,
        semanticLabel: label,
        selectedSemantics: active,
        child: SizedBox(
          height: 44,
          child: Center(
            child: Text(label, style: nunito(16, weight: 900, color: active ? Colors.white : ch.ink)),
          ),
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final ch = chromeOf(context);
    return Expanded(
      child: Semantics(
        label: '$label $value',
        child: ExcludeSemantics(
          child: Panel(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              children: [
                Text(value, style: nunito(28, weight: 1000, color: Brand.sudokuBlue)),
                Text(label, style: nunito(13, weight: 800, color: ch.sub)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final ch = chromeOf(context);
    return Row(
      children: [
        Expanded(
          child: Text(label, style: nunito(16, weight: 800, color: ch.sub)),
        ),
        Text(value, style: nunito(22, weight: 900, color: ch.ink)),
      ],
    );
  }
}
