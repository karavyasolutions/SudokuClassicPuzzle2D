import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sudoku_game/data/app_state.dart';
import 'package:sudoku_game/main.dart';

Future<void> settle(WidgetTester t, [int ms = 3000]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> loadFonts() async {
  final bytes = File('assets/fonts/Nunito.ttf').readAsBytesSync();
  final loader = FontLoader('Nunito')..addFont(Future.value(ByteData.sublistView(bytes)));
  await loader.load();
}

Future<void> runFlow(WidgetTester tester, Size size) async {
  await tester.runAsync(loadFonts);
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  final app = AppState();
  await tester.pumpWidget(SudokuApp(state: app));
  await tester.runAsync(() => Future.delayed(const Duration(seconds: 3)));
  await settle(tester);
  expect(app.screen, AppScreen.menu);

  await tester.tap(find.text('New Game'));
  await settle(tester, 600);
  expect(app.screen, AppScreen.howTo);
  await tester.ensureVisible(find.text('GOT IT!'));
  await settle(tester, 300);
  await tester.tap(find.text('GOT IT!'));
  await tester.runAsync(() => Future.delayed(const Duration(seconds: 3)));
  await settle(tester, 600);
  expect(app.screen, AppScreen.game);
  final g = app.game!;

  // Each Hint tap reveals one correct number for 10 coins (50 welcome coins).
  app.hint();
  await settle(tester, 300);
  app.hint();
  await settle(tester, 300);
  app.hint();
  await settle(tester, 300);
  expect(g.hintsUsed, 3);
  expect(app.coins, 20);
  expect(find.text('Hints used: 3'), findsOneWidget);

  // A wrong entry counts a mistake.
  final empty = List.generate(81, (i) => i).firstWhere((i) => g.values[i] == 0);
  app.tapCell(empty);
  app.tapDigit(g.puzzle.solution[empty] % 9 + 1);
  await settle(tester, 400);
  expect(g.mistakes, 1);
  app.undo();

  // Pause / resume.
  app.pause();
  await settle(tester, 500);
  expect(find.text('PAUSED'), findsOneWidget);
  app.resume();
  await settle(tester, 500);

  // Solve the rest by tapping.
  for (var i = 0; i < 81; i++) {
    if (g.values[i] == 0 || g.values[i] != g.puzzle.solution[i]) {
      app.tapCell(i);
      app.tapDigit(g.puzzle.solution[i]);
      await tester.pump(const Duration(milliseconds: 16));
    }
  }
  await settle(tester, 2600);
  expect(app.screen, AppScreen.solved);
  expect(app.lastResult!.stars, 3); // fast and under 6 mistakes (hints do not cost stars)
  expect(app.coins, greaterThan(0));
  await settle(tester, 2500);

  for (final s in [AppScreen.daily, AppScreen.stats, AppScreen.settings, AppScreen.privacy, AppScreen.newGame]) {
    app.goHome();
    await settle(tester, 400);
    app.push(s);
    await settle(tester, 800);
    expect(app.screen, s);
  }
  app.settings.darkTheme = true;
  app.settings.boardTheme = 2;
  app.saveSettings();
  app.goHome();
  await settle(tester, 400);
  app.push(AppScreen.settings);
  await settle(tester, 600);
  // Start a daily puzzle.
  app.goHome();
  await settle(tester, 300);
  await tester.runAsync(() => app.startDaily(DateTime.now()));
  await settle(tester, 600);
  expect(app.screen, AppScreen.game);
  expect(app.game!.puzzle.dailyKey, isNotNull);
  tester.view.resetPhysicalSize();
}

void main() {
  testWidgets(
    'full flow on a typical phone',
    (t) => runFlow(t, const Size(411, 891)),
    timeout: const Timeout(Duration(seconds: 90)),
  );
  testWidgets(
    'full flow on a small phone',
    (t) => runFlow(t, const Size(360, 640)),
    timeout: const Timeout(Duration(seconds: 90)),
  );
}
