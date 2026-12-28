import 'package:flutter/material.dart';

import '../../data/app_state.dart';
import '../../data/models.dart';
import '../art.dart';
import '../board.dart';
import '../coins.dart';
import '../theme.dart';
import '../widgets.dart';

/// Screen 2: the hub - continue playing in one tap.
class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key, this.interactive = true});

  final bool interactive;

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _bob = AnimationController(vsync: this, duration: const Duration(seconds: 3));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !AppScope.of(context).settings.reduceMotion) _bob.repeat();
    });
  }

  @override
  void dispose() {
    _bob.dispose();
    super.dispose();
  }

  void _newGame(AppState app) {
    if (!app.howToSeen) {
      app.howToStartsGame = true;
      app.push(AppScreen.howTo);
    } else {
      app.push(AppScreen.newGame);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final g = app.game;
    final colors = BoardColors.all[app.settings.boardTheme.clamp(0, 3)];
    return AppBackground(
      blue: true,
      child: IgnorePointer(
        ignoring: !widget.interactive,
        child: LayoutBuilder(
          builder: (context, box) {
            final compact = box.maxHeight < 700;
            final btnH = compact ? 46.0 : 54.0;
            final gap = compact ? 9.0 : 12.0;
            final font = compact ? 18.0 : 20.0;
            final saved = app.hasSavedGame;
            final buttons = <Widget>[
              if (saved) _ContinueCard(game: g!, colors: colors, compact: compact, onTap: app.continueGame),
              ChunkyButton(
                label: 'New Game',
                icon: Icons.play_arrow_rounded,
                color: Brand.green,
                height: btnH,
                fontSize: font,
                onTap: () => _newGame(app),
              ),
              ChunkyButton(
                label: 'Daily Challenge',
                icon: Icons.calendar_month_rounded,
                color: Brand.coral,
                height: btnH,
                fontSize: font,
                badge: !app.todaySolved,
                onTap: () => app.push(AppScreen.daily),
              ),
              ChunkyButton(
                label: 'Statistics',
                icon: Icons.bar_chart_rounded,
                color: Brand.blueBtn,
                height: btnH,
                fontSize: font,
                onTap: () => app.push(AppScreen.stats),
              ),
              ChunkyButton(
                label: 'Settings',
                icon: Icons.settings_rounded,
                color: Brand.purple,
                height: btnH,
                fontSize: font,
                onTap: () => app.push(AppScreen.settings),
              ),
              ChunkyButton(
                label: 'How to Play',
                icon: Icons.help_rounded,
                color: Brand.orange,
                height: btnH,
                fontSize: font,
                onTap: () {
                  app.howToStartsGame = false;
                  app.push(AppScreen.howTo);
                },
              ),
            ];
            return Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height:
                      (compact ? box.maxHeight * 0.19 : box.maxHeight * 0.22) + MediaQuery.paddingOf(context).bottom,
                  child: ExcludeSemantics(
                    child: Column(
                      children: [
                        Expanded(
                          child: AnimatedBuilder(
                            animation: _bob,
                            builder: (context, _) => MascotScene(bob: _bob.value),
                          ),
                        ),
                        Container(height: MediaQuery.paddingOf(context).bottom, color: Brand.sunny),
                      ],
                    ),
                  ),
                ),
                SafeArea(
                  // Scrolls only when a small phone with a banner ad is too short.
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 34),
                    child: Column(
                      children: [
                        const SizedBox(height: 6),
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [WatchAdButton(), CoinChip()],
                        ),
                        Crown(size: compact ? 38 : 48),
                        Semantics(
                          header: true,
                          label: 'Sudoku Classic Puzzle 2D',
                          child: ExcludeSemantics(
                            child: Text(
                              'Sudoku',
                              style: nunito(compact ? 50 : 62, weight: 1000, color: Colors.white, height: 1.05)
                                  .copyWith(
                                    shadows: const [
                                      Shadow(color: Color(0x55102A80), offset: Offset(0, 4), blurRadius: 2),
                                    ],
                                  ),
                            ),
                          ),
                        ),
                        Text(
                          'Think  •  Fill  •  Win',
                          style: nunito(compact ? 15 : 17, weight: 800, color: Colors.white.withValues(alpha: 0.92)),
                        ),
                        SizedBox(height: compact ? 14 : 26),
                        for (var i = 0; i < buttons.length; i++) ...[if (i > 0) SizedBox(height: gap), buttons[i]],
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Continue button with a live preview of the saved board.
class _ContinueCard extends StatelessWidget {
  const _ContinueCard({required this.game, required this.colors, required this.compact, required this.onTap});

  final GameState game;
  final BoardColors colors;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final sub =
        '${game.puzzle.dailyKey != null ? 'Daily ' : ''}${game.puzzle.difficulty.label} • ${formatTime(game.elapsedMs)}';
    final h = compact ? 54.0 : 64.0;
    return Tile3D(
      face: Colors.white,
      lip: const Color(0xFFB9CBF5),
      depth: 6,
      radius: 20,
      onTap: () {
        app.sfx.press();
        onTap();
      },
      semanticLabel: 'Continue, $sub',
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: SizedBox(
        height: h,
        child: Row(
          children: [
            SizedBox(
              width: h - 10,
              child: MiniBoard(
                values: game.values,
                givens: game.puzzle.givens,
                colors: colors,
                highlight: {
                  for (var i = 0; i < 81; i++)
                    if (app.settings.showMistakes && game.isWrong(i)) i: colors.mistakeBg,
                },
                fontScale: 0.9,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Continue', style: nunito(compact ? 19 : 21, weight: 1000, color: Brand.header)),
                  Text(sub, style: nunito(13, weight: 800, color: const Color(0xFF55617F))),
                ],
              ),
            ),
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(color: Brand.header, shape: BoxShape.circle),
              child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 30),
            ),
            const SizedBox(width: 4),
          ],
        ),
      ),
    );
  }
}
