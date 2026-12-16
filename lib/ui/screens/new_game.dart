import 'package:flutter/material.dart';

import '../../data/app_state.dart';
import '../../data/models.dart';
import '../../engine/generator.dart';
import '../theme.dart';
import '../widgets.dart';

/// Screen 3: five clear difficulty cards.
class NewGameScreen extends StatefulWidget {
  const NewGameScreen({super.key});

  @override
  State<NewGameScreen> createState() => _NewGameScreenState();
}

class _NewGameScreenState extends State<NewGameScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _in = AnimationController(vsync: this, duration: const Duration(milliseconds: 520))
    ..forward();

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  Future<void> _pick(AppState app, Difficulty d) async {
    if (d == Difficulty.expert && !app.expertUnlocked) {
      final go = await confirmDialog(
        context,
        title: 'Expert is locked',
        message:
            'Solve ${kExpertUnlock - app.hardSolved} more Hard puzzle(s) to unlock Expert.\n'
            'Feeling brave? You can still try it now.',
        ok: 'TRY IT ANYWAY',
        okColor: Brand.mistake,
        cancel: 'Not yet',
      );
      if (!go) return;
    }
    if (app.hasSavedGame) {
      if (!mounted) return;
      final ok = await confirmDialog(
        context,
        title: 'Start a new puzzle?',
        message: 'Your game in progress will be replaced.',
        ok: 'START NEW',
        okColor: Brand.success,
      );
      if (!ok) return;
    }
    await app.startNewGame(d);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final ch = chromeOf(context);
    final reduce = app.settings.reduceMotion;
    return AppBackground(
      digits: false,
      child: SafeArea(
        child: Column(
          children: [
            const TitleBar(title: 'NEW GAME'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                children: [
                  for (final d in Difficulty.values)
                    AnimatedBuilder(
                      animation: _in,
                      builder: (context, child) {
                        final start = d.index * 0.08; // 40 ms stagger
                        final t = reduce
                            ? 1.0
                            : Curves.easeOutCubic.transform(((_in.value - start) / 0.6).clamp(0.0, 1.0));
                        return Opacity(
                          opacity: t,
                          child: Transform.translate(offset: Offset(60 * (1 - t), 0), child: child),
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: _LevelCard(
                          d: d,
                          best: app.bestTime(d),
                          locked: d == Difficulty.expert && !app.expertUnlocked,
                          progress: app.hardSolved,
                          onTap: () => _pick(app, d),
                        ),
                      ),
                    ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.verified_rounded, color: Brand.success, size: 20),
                      const SizedBox(width: 6),
                      Text('Every puzzle has exactly one solution', style: nunito(14, weight: 700, color: ch.sub)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LevelCard extends StatelessWidget {
  const _LevelCard({
    required this.d,
    required this.best,
    required this.locked,
    required this.progress,
    required this.onTap,
  });

  final Difficulty d;
  final int? best;
  final bool locked;
  final int progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ch = chromeOf(context);
    final color = Brand.level(d);
    final bestText = best == null ? '--:--' : 'Best ${formatTime(best!)}';
    return Tile3D(
      face: ch.card,
      lip: ch.cardLip,
      depth: 6,
      radius: 20,
      onTap: onTap,
      semanticLabel:
          '${d.label}, ${d.clueText}, difficulty ${d.index + 1} of 5, '
          '${best == null ? 'no best time yet' : 'best time ${formatTime(best!)}'}${locked ? ', locked' : ''}',
      child: SizedBox(
        height: 84,
        child: Row(
          children: [
            Container(
              width: 14,
              decoration: BoxDecoration(
                color: color,
                borderRadius: const BorderRadius.horizontal(left: Radius.circular(20)),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(d.label, style: nunito(22, weight: 900, color: ch.ink)),
                      if (locked) ...[
                        const SizedBox(width: 8),
                        Icon(Icons.lock_rounded, size: 18, color: ch.sub),
                        Text(' $progress/$kExpertUnlock Hard', style: nunito(12, weight: 800, color: ch.sub)),
                      ],
                    ],
                  ),
                  Text(d.clueText, style: nunito(14, weight: 700, color: ch.sub)),
                ],
              ),
            ),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Row(
                  children: [
                    for (var i = 0; i < 5; i++)
                      Container(
                        width: 10,
                        height: 10,
                        margin: const EdgeInsets.only(left: 4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i <= d.index ? color : ch.sub.withValues(alpha: 0.2),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(bestText, style: nunito(13, weight: 800, color: ch.sub)),
              ],
            ),
            const SizedBox(width: 16),
          ],
        ),
      ),
    );
  }
}
