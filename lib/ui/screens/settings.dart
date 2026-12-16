import 'dart:math';

import 'package:flutter/material.dart';

import '../../engine/exact_solver.dart';

import '../../data/app_state.dart';
import '../board.dart';
import '../theme.dart';
import '../widgets.dart';

/// Screen 10: helpers and comfort options, applied live.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  static final List<int> _preview = () {
    final g = ExactSolver.randomFullGrid(Random(5));
    return [for (var i = 0; i < 81; i++) (i * 7 + i ~/ 9) % 3 == 0 ? g[i] : 0];
  }();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = app.settings;
    final ch = chromeOf(context);
    final colors = BoardColors.all[s.boardTheme.clamp(0, 3)];

    void set(void Function() f) {
      f();
      app.saveSettings();
    }

    return AppBackground(
      digits: false,
      child: SafeArea(
        child: Column(
          children: [
            const TitleBar(title: 'SETTINGS'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
                children: [
                  Center(
                    child: SizedBox(
                      width: 170,
                      child: ExcludeSemantics(
                        child: MiniBoard(
                          values: _preview,
                          colors: colors,
                          fontScale: const [0.92, 1.0, 1.12][s.digitSize.clamp(0, 2)],
                          highlight: {
                            for (final c in const [36, 37, 38, 39, 40, 41, 42, 43, 44, 4, 13, 22, 31, 49, 58, 67, 76])
                              c: colors.region,
                            if (s.highlightSame) ...{39: colors.same, 4: colors.same},
                            40: colors.selected,
                            if (s.showMistakes) 2: colors.mistakeBg,
                          },
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const _Header('Sound & feel'),
                  _Toggle('Sound effects', s.sound, (v) => set(() => s.sound = v)),
                  _Toggle('Music', s.music, (v) {
                    set(() => s.music = v);
                    app.sfx.setMusic(v);
                  }),
                  _Toggle('Haptics', s.haptics, (v) => set(() => s.haptics = v)),
                  _Toggle(
                    'Reduce motion',
                    s.reduceMotion,
                    (v) => set(() => s.reduceMotion = v),
                    sub: 'No confetti, ripples or 3D tilt',
                  ),
                  const _Header('Helpers'),
                  _Toggle('Highlight same digits', s.highlightSame, (v) => set(() => s.highlightSame = v)),
                  _Toggle(
                    'Show mistakes',
                    s.showMistakes,
                    (v) => set(() => s.showMistakes = v),
                    sub: 'Wrong numbers turn red with a cross',
                  ),
                  _Toggle(
                    'Auto-remove notes',
                    s.autoRemoveNotes,
                    (v) => set(() => s.autoRemoveNotes = v),
                    sub: 'Placing a number clears that note nearby',
                  ),
                  const _Header('Look'),
                  _Toggle('Dark theme', s.darkTheme, (v) => set(() => s.darkTheme = v)),
                  Padding(
                    padding: const EdgeInsets.only(top: 4, bottom: 10),
                    child: Text('Board theme', style: nunito(15, weight: 900, color: ch.sub)),
                  ),
                  Row(
                    children: [
                      for (var i = 0; i < 4; i++) ...[
                        if (i > 0) const SizedBox(width: 10),
                        Expanded(
                          child: Tile3D(
                            face: BoardColors.all[i].cell,
                            lip: BoardColors.all[i].lip,
                            depth: 5,
                            radius: 16,
                            border: Border.all(
                              color: s.boardTheme == i ? Brand.sudokuBlue : Colors.transparent,
                              width: 3,
                            ),
                            onTap: () => set(() => s.boardTheme = i),
                            semanticLabel: '${BoardColors.all[i].name} board theme',
                            selectedSemantics: s.boardTheme == i,
                            child: SizedBox(
                              height: 70,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    width: 22,
                                    height: 22,
                                    decoration: BoxDecoration(color: BoardColors.all[i].swatch, shape: BoxShape.circle),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    BoardColors.all[i].name,
                                    style: nunito(11, weight: 900, color: BoardColors.all[i].given),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text('Digit size', style: nunito(15, weight: 900, color: ch.sub)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      for (var i = 0; i < 3; i++) ...[
                        if (i > 0) const SizedBox(width: 10),
                        Expanded(
                          child: Tile3D(
                            face: s.digitSize == i ? Brand.sudokuBlue : ch.card,
                            lip: s.digitSize == i ? Brand.digitBlue : ch.cardLip,
                            depth: 4,
                            radius: 14,
                            onTap: () => set(() => s.digitSize = i),
                            semanticLabel: '${const ['Normal', 'Large', 'Extra large'][i]} digits',
                            selectedSemantics: s.digitSize == i,
                            child: SizedBox(
                              height: 48,
                              child: Center(
                                child: Text(
                                  '9',
                                  style: nunito(
                                    const [20.0, 26.0, 32.0][i],
                                    weight: 900,
                                    color: s.digitSize == i ? Colors.white : ch.ink,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  _Toggle('Bold digits', s.boldDigits, (v) => set(() => s.boldDigits = v)),
                  const _Header('More options'),
                  _Toggle(
                    'Mistake limit',
                    s.mistakeLimit,
                    (v) => set(() => s.mistakeLimit = v),
                    sub: '$kMistakeLimit mistakes end the puzzle (off = no losing)',
                  ),
                  _Toggle('Hide timer', s.hideTimer, (v) => set(() => s.hideTimer = v)),
                  _Toggle('Tap-number-first mode', s.tapNumberFirst, (v) {
                    set(() => s.tapNumberFirst = v);
                    app.activeDigit = 0;
                  }, sub: 'Pick a number, then tap many cells'),
                  _Toggle(
                    'Left-hand layout',
                    s.leftHanded,
                    (v) => set(() => s.leftHanded = v),
                    sub: 'Mirrors the tools for your left thumb',
                  ),
                  const _Header('Data'),
                  ChunkyButton(
                    label: 'Reset statistics',
                    color: const Color(0xFF8E97C2),
                    height: 50,
                    fontSize: 17,
                    onTap: () async {
                      final ok = await confirmDialog(
                        context,
                        title: 'Reset statistics?',
                        message: 'Games, best times, streaks and coins will be cleared. This cannot be undone.',
                        ok: 'RESET',
                        okColor: Brand.mistake,
                      );
                      if (ok) {
                        app.resetStatistics();
                        app.showToast('Statistics reset');
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  ChunkyButton(
                    label: 'Delete saved game',
                    color: const Color(0xFF8E97C2),
                    height: 50,
                    fontSize: 17,
                    onTap: app.hasSavedGame
                        ? () async {
                            final ok = await confirmDialog(
                              context,
                              title: 'Delete saved game?',
                              message: 'Your puzzle in progress will be removed.',
                              ok: 'DELETE',
                              okColor: Brand.mistake,
                            );
                            if (ok) {
                              app.deleteSavedGame();
                              app.showToast('Saved game deleted');
                            }
                          }
                        : null,
                  ),
                  const SizedBox(height: 18),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      TextButton(
                        onPressed: () {
                          app.howToStartsGame = false;
                          app.push(AppScreen.howTo);
                        },
                        child: Text('How to play', style: nunito(15, weight: 800, color: Brand.digitBlue)),
                      ),
                      Text('|', style: nunito(15, color: ch.sub)),
                      TextButton(
                        onPressed: () => app.push(AppScreen.privacy),
                        child: Text('Privacy policy', style: nunito(15, weight: 800, color: Brand.digitBlue)),
                      ),
                      Text('|  v1.0.0', style: nunito(15, weight: 700, color: ch.sub)),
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

class _Header extends StatelessWidget {
  const _Header(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
    child: Semantics(
      header: true,
      child: Text(text.toUpperCase(), style: nunito(14, weight: 1000, color: Brand.sudokuBlue, spacing: 1.2)),
    ),
  );
}

/// A white card row with a chunky sliding toggle (150 ms + haptic tick).
class _Toggle extends StatelessWidget {
  const _Toggle(this.label, this.value, this.onChanged, {this.sub});

  final String label;
  final String? sub;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final ch = chromeOf(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        toggled: value,
        label: sub == null ? label : '$label. $sub',
        button: true,
        excludeSemantics: true,
        onTap: () => onChanged(!value),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            app.sfx.tap();
            onChanged(!value);
          },
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            decoration: BoxDecoration(
              color: ch.card,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [BoxShadow(color: ch.cardLip, offset: const Offset(0, 3))],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: nunito(16, weight: 800, color: ch.ink)),
                      if (sub != null) Text(sub!, style: nunito(12.5, weight: 700, color: ch.sub)),
                    ],
                  ),
                ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 58,
                  height: 32,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: value ? Brand.sudokuBlue : ch.sub.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: value ? Brand.digitBlue : ch.sub.withValues(alpha: 0.35),
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: AnimatedAlign(
                    duration: const Duration(milliseconds: 150),
                    curve: Curves.easeOutBack,
                    alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(
                      width: 26,
                      height: 26,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 3, offset: Offset(0, 1))],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
