import 'dart:math';

import 'package:flutter/material.dart';

import '../../data/app_state.dart';
import '../../data/coin_wallet.dart';
import '../../data/models.dart';
import '../board.dart';
import '../coins.dart';
import '../theme.dart';
import '../widgets.dart';

/// Screen 5: the board, tools and number pad - everything one thumb away.
/// Screen 6 (Pause) is an overlay here so it can flip the very same board.
class GameScreen extends StatelessWidget {
  const GameScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final g = app.boardGame;
    if (g == null) return const AppBackground(child: SizedBox());
    final ch = chromeOf(context);
    final s = app.settings;
    final hintVisible = g.hint != null && g.hintStage > 0 && !app.paused && !app.hintBannerHidden;

    return AppBackground(
      digits: false,
      child: Stack(
        children: [
          LayoutBuilder(
            builder: (context, box) {
              final w = box.maxWidth;
              final padH = (w * 0.025).clamp(6.0, 20.0);
              final compact = box.maxHeight < 700;
              return Column(
                children: [
                  _Header(game: g),
                  if (s.tapNumberFirst && app.activeDigit == 0 && !app.paused && app.game != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text('Pick a number, then tap cells', style: nunito(13, weight: 800, color: ch.sub)),
                    ),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(padH, compact ? 6 : 12, padH, 0),
                      child: LayoutBuilder(
                        builder: (context, b) {
                          final size = min(b.maxWidth, b.maxHeight);
                          return Center(
                            child: SizedBox(
                              width: size,
                              height: size,
                              child: SudokuBoard(game: g, hidden: app.paused),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 200),
                    child: hintVisible ? _HintBanner(game: g) : _HintCounter(compact: compact),
                  ),
                  SizedBox(height: compact ? 8 : 14),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: padH + 4),
                    child: _NumberPad(game: g, compact: compact),
                  ),
                  SizedBox(height: compact ? 8 : 14),
                  _ToolBar(game: g, compact: compact),
                ],
              );
            },
          ),
          if (app.celebrating && !s.reduceMotion) const Positioned.fill(child: Confetti()),
          if (app.paused) _PauseOverlay(game: g),
          if (app.gameOver) _LimitOverlay(game: g),
        ],
      ),
    );
  }
}

/// Blue header: back, level, mistakes, clock timer and pause.
class _Header extends StatelessWidget {
  const _Header({required this.game});

  final GameState game;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = app.settings;
    final limit = s.mistakeLimit && !game.limitLifted;
    final top = MediaQuery.paddingOf(context).top;
    final dark = chromeOf(context).dark;
    final back = _HeaderIcon(icon: Icons.arrow_back_rounded, label: 'Back to menu', onTap: app.leaveToHome);
    final pause = _HeaderIcon(
      icon: app.paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
      label: app.paused ? 'Resume' : 'Pause',
      onTap: app.paused ? app.resume : app.pause,
    );
    final mistakesText = limit ? 'Mistakes ${game.mistakes}/$kMistakeLimit' : 'Mistakes ${game.mistakes}';
    return Container(
      padding: EdgeInsets.fromLTRB(12, top + 8, 12, 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark ? [const Color(0xFF2A3E9E), const Color(0xFF1C2A70)] : [Brand.skyTop, Brand.header],
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(26)),
        boxShadow: const [BoxShadow(color: Color(0x33102A80), blurRadius: 10, offset: Offset(0, 4))],
      ),
      child: Row(
        children: [
          s.leftHanded ? pause : back,
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${game.puzzle.dailyKey != null ? 'Daily • ' : ''}${game.puzzle.difficulty.label}',
                  style: nunito(21, weight: 1000, color: Colors.white),
                  overflow: TextOverflow.ellipsis,
                ),
                if (s.showMistakes)
                  Semantics(
                    label:
                        '${limit ? 'Mistakes ${game.mistakes} of $kMistakeLimit' : 'Mistakes ${game.mistakes}'}, '
                        '${game.stars} stars so far',
                    child: ExcludeSemantics(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.close_rounded,
                              size: 15,
                              color: game.mistakes > 0 ? const Color(0xFFFFC2C4) : Colors.white70,
                            ),
                            const SizedBox(width: 2),
                            Text(
                              mistakesText,
                              style: nunito(
                                14,
                                weight: 800,
                                color: game.mistakes > 0
                                    ? const Color(0xFFFFD6D8)
                                    : Colors.white.withValues(alpha: 0.85),
                              ),
                            ),
                            const SizedBox(width: 8),
                            _LiveStars(stars: game.stars),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          CoinChip(onTap: () => showCoinHistory(context)),
          const SizedBox(width: 8),
          if (!s.hideTimer)
            Semantics(
              label: 'Time ${formatTime(game.elapsedMs)}',
              child: ExcludeSemantics(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.access_time_rounded, color: Colors.white, size: 20),
                      const SizedBox(width: 6),
                      Text(formatTime(game.elapsedMs), style: nunito(18, weight: 900, color: Colors.white)),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(width: 10),
          s.leftHanded ? back : pause,
        ],
      ),
    );
  }
}

class _HeaderIcon extends StatelessWidget {
  const _HeaderIcon({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 46,
      child: Tile3D(
        face: const Color(0xFF5B95FF),
        lip: const Color(0xFF1B47B8),
        depth: 4,
        radius: 14,
        onTap: () {
          AppScope.of(context).sfx.tap();
          onTap();
        },
        semanticLabel: label,
        child: SizedBox(height: 44, child: Icon(icon, color: Colors.white, size: 28)),
      ),
    );
  }
}

class _HintBanner extends StatelessWidget {
  const _HintBanner({required this.game});

  final GameState game;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final h = game.hint!;
    final text = game.hintStage == 1 ? h.areaText : h.cellText;
    final next = game.hintStage == 1 ? 'Tap Hint again to see the cell' : 'Tap Hint again to fill it in';
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
      child: Semantics(
        liveRegion: true,
        child: Tile3D(
          face: const Color(0xFFFFF3E3),
          lip: const Color(0xFFF2C793),
          depth: 4,
          radius: 16,
          gloss: false,
          padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
          child: Row(
            children: [
              const Icon(Icons.lightbulb_rounded, color: Brand.hint, size: 30),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(text, style: nunito(15, weight: 800, color: const Color(0xFF4A3216))),
                    const SizedBox(height: 2),
                    Text(next, style: nunito(12, weight: 700, color: const Color(0xFF8A5A1E))),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Hide hint',
                onPressed: app.dismissHint,
                icon: const Icon(Icons.close_rounded, color: Color(0xFF8A5A1E)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom blue tool bar: Undo, Erase, Hint, Notes.
class _ToolBar extends StatelessWidget {
  const _ToolBar({required this.game, required this.compact});

  final GameState game;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final bottom = MediaQuery.paddingOf(context).bottom;
    final dark = chromeOf(context).dark;
    final tools = [
      _ToolItem(icon: Icons.undo_rounded, label: 'Undo', compact: compact, onTap: app.undo),
      _ToolItem(icon: Icons.cleaning_services_rounded, label: 'Erase', compact: compact, onTap: app.erase),
      _ToolItem(
        icon: Icons.lightbulb_rounded,
        label: 'Hint',
        compact: compact,
        badge: '${CoinRules.hintCost}',
        coinBadge: true,
        semantic: 'Hint, costs ${CoinRules.hintCost} coins',
        iconColor: Brand.gold,
        onTap: () => onHintTap(context),
      ),
      _ToolItem(
        icon: Icons.edit_rounded,
        label: app.notesMode ? 'Notes ON' : 'Notes',
        semantic: app.notesMode ? 'Notes, on' : 'Notes, off',
        compact: compact,
        active: app.notesMode,
        onTap: app.toggleNotes,
      ),
    ];
    return Container(
      padding: EdgeInsets.fromLTRB(14, compact ? 10 : 14, 14, bottom + (compact ? 10 : 14)),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark ? [const Color(0xFF2A3E9E), const Color(0xFF1C2A70)] : [Brand.header, Brand.skyBottom],
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
      ),
      child: Row(
        children: [
          for (final t in app.settings.leftHanded ? tools.reversed : tools)
            Expanded(
              child: Padding(padding: const EdgeInsets.symmetric(horizontal: 5), child: t),
            ),
        ],
      ),
    );
  }
}

class _ToolItem extends StatelessWidget {
  const _ToolItem({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.compact,
    this.semantic,
    this.badge,
    this.coinBadge = false,
    this.iconColor = Colors.white,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final String? semantic;
  final VoidCallback onTap;
  final bool compact;
  final String? badge;

  /// Shows the badge as a gold coin price instead of a red counter.
  final bool coinBadge;
  final Color iconColor;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final face = active ? Brand.orange : const Color(0xFF4A85FA);
    return Stack(
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: [
        Tile3D(
          face: face,
          lip: active ? Brand.darker(Brand.orange, 0.2) : const Color(0xFF173FA8),
          depth: 4,
          radius: 16,
          onTap: () {
            AppScope.of(context).sfx.tap();
            onTap();
          },
          semanticLabel: semantic ?? (badge == null ? label : '$label, $badge left'),
          selectedSemantics: active,
          child: SizedBox(
            height: compact ? 54 : 62,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: active ? Colors.white : iconColor, size: compact ? 24 : 28),
                const SizedBox(height: 2),
                Text(label, style: nunito(13, weight: 900, color: Colors.white)),
              ],
            ),
          ),
        ),
        if (badge != null)
          Positioned(
            right: -4,
            top: -6,
            child: Container(
              padding: EdgeInsets.fromLTRB(coinBadge ? 3 : 7, 1, 7, 1),
              decoration: BoxDecoration(
                color: coinBadge ? const Color(0xFF1C2A70) : Brand.coral,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (coinBadge) ...[const GoldCoin(size: 14), const SizedBox(width: 3)],
                  Text(badge!, style: nunito(12, weight: 900, color: Colors.white)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Number pad in two rows (1-5 / 6-9 + erase), each key showing how many are left.
class _NumberPad extends StatelessWidget {
  const _NumberPad({required this.game, required this.compact});

  final GameState game;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = app.settings;
    final ch = chromeOf(context);
    return LayoutBuilder(
      builder: (context, box) {
        const gap = 8.0;
        final w = (box.maxWidth - gap * 4) / 5;
        final h = compact ? 50.0 : 58.0;

        Widget key(int d) {
          final placed = game.placedCount(d);
          final left = max(0, 9 - placed);
          final done = left == 0;
          final active = s.tapNumberFirst && app.activeDigit == d;
          final peek = app.peekDigit == d;
          final Color face, ink;
          if (done) {
            face = ch.dark ? const Color(0xFF2C3656) : const Color(0xFFE4E8F2);
            ink = ch.dark ? const Color(0xFF6A7598) : const Color(0xFFA8B0C6);
          } else if (active) {
            face = Brand.orange;
            ink = Colors.white;
          } else if (app.notesMode) {
            face = ch.dark ? const Color(0xFF34457C) : const Color(0xFFE3EBFF);
            ink = ch.dark ? const Color(0xFFB7C9FF) : const Color(0xFF5A78E6);
          } else {
            face = ch.card;
            ink = ch.dark ? const Color(0xFF9DB6FF) : Brand.header;
          }
          return SizedBox(
            width: w,
            child: Tile3D(
              face: face,
              lip: done || active ? null : ch.cardLip,
              depth: 5,
              radius: 14,
              border: peek ? Border.all(color: Brand.gold, width: 3) : null,
              onTap: done && !app.notesMode ? null : () => app.tapDigit(d),
              onLongPress: () => app.longPressDigit(d),
              semanticLabel: done ? '$d, all placed' : '${app.notesMode ? 'Note' : 'Number'} $d, $left left',
              selectedSemantics: active,
              child: SizedBox(
                height: h,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('$d', style: nunito(compact ? 27 : 31, weight: 900, color: ink, height: 1.0)),
                    Text(
                      done ? ' ' : '$left left',
                      style: nunito(11, weight: 800, color: active ? Colors.white : ch.sub, height: 1.1),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final erase = SizedBox(
          width: w,
          child: Tile3D(
            face: Brand.coral,
            depth: 5,
            radius: 14,
            onTap: app.erase,
            semanticLabel: 'Erase',
            child: SizedBox(
              height: h,
              child: const Icon(Icons.backspace_rounded, color: Colors.white, size: 26),
            ),
          ),
        );
        final row2 = <Widget>[for (var d = 6; d <= 9; d++) key(d)];
        s.leftHanded ? row2.insert(0, erase) : row2.add(erase);
        return Column(
          children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [for (var d = 1; d <= 5; d++) key(d)]),
            SizedBox(height: compact ? 8 : 10),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: row2),
          ],
        );
      },
    );
  }
}

class _PauseOverlay extends StatelessWidget {
  const _PauseOverlay({required this.game});

  final GameState game;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final ch = chromeOf(context);
    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black.withValues(alpha: 0.35),
        child: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: app.settings.reduceMotion ? 1 : 0.9, end: 1),
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutBack,
            builder: (context, v, child) => Transform.scale(scale: v, child: child),
            child: SizedBox(
              width: 300,
              child: Panel(
                padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      header: true,
                      child: Text('PAUSED', style: nunito(34, weight: 1000, color: Brand.sudokuBlue)),
                    ),
                    Text('Board hidden while paused', style: nunito(14, weight: 700, color: ch.sub)),
                    const SizedBox(height: 8),
                    Text(formatTime(game.elapsedMs), style: nunito(30, weight: 900, color: ch.ink)),
                    const SizedBox(height: 18),
                    ChunkyButton(
                      label: 'RESUME',
                      icon: Icons.play_arrow_rounded,
                      color: Brand.sudokuBlue,
                      onTap: app.resume,
                    ),
                    const SizedBox(height: 14),
                    ChunkyButton(
                      label: 'RESTART',
                      icon: Icons.refresh_rounded,
                      color: Brand.hint,
                      height: 56,
                      fontSize: 20,
                      onTap: () async {
                        if (game.entries > 10) {
                          final ok = await confirmDialog(
                            context,
                            title: 'Restart this puzzle?',
                            message: 'All your numbers and notes will be cleared.',
                            ok: 'RESTART',
                            okColor: Brand.hint,
                          );
                          if (!ok) return;
                        }
                        app.restart();
                      },
                    ),
                    const SizedBox(height: 14),
                    ChunkyButton(
                      label: 'HOME',
                      icon: Icons.home_rounded,
                      color: const Color(0xFF8E97C2),
                      height: 50,
                      fontSize: 18,
                      onTap: app.leaveToHome,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Optional mistake limit reached: gentle, non-shaming choices.
class _LimitOverlay extends StatelessWidget {
  const _LimitOverlay({required this.game});

  final GameState game;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final ch = chromeOf(context);
    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black.withValues(alpha: 0.45),
        child: Center(
          child: SizedBox(
            width: 310,
            child: Panel(
              padding: const EdgeInsets.all(22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.sentiment_satisfied_alt_rounded, color: Brand.hint, size: 56),
                  Semantics(
                    header: true,
                    child: Text('Out of chances', style: nunito(28, weight: 1000, color: ch.ink)),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'That was $kMistakeLimit mistakes. Every puzzle is great practice - want to try again?',
                    textAlign: TextAlign.center,
                    style: nunito(15, weight: 700, color: ch.sub),
                  ),
                  const SizedBox(height: 18),
                  ChunkyButton(label: 'TRY AGAIN', color: Brand.sudokuBlue, onTap: app.restart),
                  const SizedBox(height: 12),
                  ChunkyButton(
                    label: 'KEEP PLAYING',
                    sub: 'mistake limit off for this puzzle',
                    color: Brand.success,
                    height: 58,
                    fontSize: 19,
                    onTap: app.keepPlayingAfterLimit,
                  ),
                  const SizedBox(height: 12),
                  ChunkyButton(
                    label: 'HOME',
                    color: const Color(0xFF8E97C2),
                    height: 48,
                    fontSize: 18,
                    onTap: app.leaveToHome,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Stars the player would get if they finished now (drops with hints/mistakes).
class _LiveStars extends StatelessWidget {
  const _LiveStars({required this.stars});

  final int stars;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 3; i++)
          AnimatedScale(
            scale: i < stars ? 1 : 0.8,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutBack,
            child: Icon(
              Icons.star_rounded,
              size: 17,
              color: i < stars ? Brand.gold : Colors.white.withValues(alpha: 0.3),
            ),
          ),
      ],
    );
  }
}

/// "Hints used: 3 • Coins spent: 30" for the current puzzle.
class _HintCounter extends StatelessWidget {
  const _HintCounter({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final ch = chromeOf(context);
    final used = app.hintsUsed;
    return SizedBox(
      width: double.infinity,
      child: Padding(
        padding: EdgeInsets.only(top: compact ? 4 : 8),
        child: Center(
          child: Semantics(
            label: 'Hints used $used, coins spent ${app.hintCoinsSpent}',
            child: ExcludeSemantics(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: ch.dark ? Colors.white.withValues(alpha: 0.08) : Brand.sudokuBlue.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.lightbulb_rounded, color: Brand.gold, size: 16),
                    const SizedBox(width: 4),
                    Text('Hints used: $used', style: nunito(13, weight: 800, color: ch.sub)),
                    Text('  •  ', style: nunito(13, weight: 800, color: ch.sub)),
                    const GoldCoin(size: 14),
                    const SizedBox(width: 4),
                    Text('Coins spent: ${app.hintCoinsSpent}', style: nunito(13, weight: 800, color: ch.sub)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
