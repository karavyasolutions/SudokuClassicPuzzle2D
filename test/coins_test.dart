import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sudoku_game/ads/rewarded_ads.dart';
import 'package:sudoku_game/data/app_state.dart';
import 'package:sudoku_game/data/coin_wallet.dart';
import 'package:sudoku_game/engine/generator.dart';

import 'ads_test.dart' show FakeBackend, FakeInterstitial, Mode;

Future<AppState> freshApp([Map<String, Object> prefs = const {}]) async {
  SharedPreferences.setMockInitialValues(prefs);
  final app = AppState();
  await app.load();
  return app;
}

/// Restarts the app on the same saved data.
Future<AppState> restart() async {
  final app = AppState();
  await app.load();
  return app;
}

Future<AppState> playing({int coins = 50}) async {
  final app = await freshApp({'coins': coins, 'coinWelcomeBonusGiven': true});
  await app.startNewGame(Difficulty.beginner);
  return app;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('wallet', () {
    test('a new account gets 50 coins, once', () async {
      final app = await freshApp();
      expect(app.coins, CoinRules.welcomeBonus);
      expect(app.wallet.history.single.type, CoinTxType.welcomeBonus);
      final again = await restart();
      expect(again.coins, 50); // not credited a second time
      expect(again.wallet.history.length, 1);
    });

    test('an existing player gets the 50 once and keeps their balance', () async {
      final app = await freshApp({'coins': 30});
      expect(app.coins, 80);
      expect((await restart()).coins, 80);
    });

    test('the balance survives a restart', () async {
      final app = await playing(coins: 50);
      app.hint();
      expect(app.coins, 40);
      final again = await restart();
      expect(again.coins, 40);
      expect(again.wallet.history.first.type, CoinTxType.hint);
    });

    test('the balance can never go negative', () async {
      SharedPreferences.setMockInitialValues({'coins': -20, 'coinWelcomeBonusGiven': true});
      final prefs = await SharedPreferences.getInstance();
      final w = CoinWallet(prefs)..load();
      expect(w.balance, 0);
      expect(w.trySpend(10, CoinTxType.hint), isNull);
      expect(w.balance, 0);
      expect(w.credit(-5, CoinTxType.rewardedAd), isNull);
      expect(w.balance, 0);
    });

    test('history records id, type, amount, before, after and time', () async {
      final app = await playing(coins: 50);
      app.hint();
      final tx = app.wallet.history.first;
      expect(tx.id, isNotEmpty);
      expect(tx.type, CoinTxType.hint);
      expect(tx.amount, -10);
      expect(tx.balanceBefore, 50);
      expect(tx.balanceAfter, 40);
      expect(DateTime.now().difference(tx.at).inMinutes, lessThan(1));
      final back = CoinTransaction.fromJson(tx.toJson())!;
      expect(back.id, tx.id);
      expect(back.balanceAfter, 40);
    });
  });

  group('hints', () {
    int empties(AppState app) => app.game!.values.where((v) => v == 0).length;

    test('395 coins: each hint reveals a correct number and costs 10', () async {
      final app = await playing(coins: 395);
      for (final expected in [385, 375, 365, 355]) {
        final before = empties(app);
        expect(app.hint(), HintResult.filled);
        expect(app.coins, expected);
        expect(empties(app), before - 1);
        final c = app.selected;
        expect(app.game!.values[c], app.game!.puzzle.solution[c]);
      }
      expect(app.hintsUsed, 4);
      expect(app.hintCoinsSpent, 40);
    });

    test('no 3-hint limit: hints keep working while coins last', () async {
      final app = await playing(coins: 100);
      for (var i = 0; i < 10; i++) {
        expect(app.hint(), HintResult.filled);
      }
      expect(app.coins, 0);
      expect(app.hint(), HintResult.needCoins);
    });

    test('balance 10 -> hint -> 0', () async {
      final app = await playing(coins: 10);
      expect(app.hint(), HintResult.filled);
      expect(app.coins, 0);
    });

    test('balance 9 blocks the hint and charges nothing', () async {
      final app = await playing(coins: 9);
      final before = List.of(app.game!.values);
      expect(app.hint(), HintResult.needCoins);
      expect(app.coins, 9);
      expect(app.game!.values, before);
      expect(app.hintsUsed, 0);
    });

    test('balance 0 blocks the hint, never negative', () async {
      final app = await playing(coins: 0);
      expect(app.hint(), HintResult.needCoins);
      expect(app.coins, 0);
    });

    test('a wrong number is replaced by the right one; correct ones are never touched', () async {
      final app = await playing(coins: 50);
      final g = app.game!;
      final i = List.generate(81, (i) => i).firstWhere((i) => g.values[i] == 0);
      final wrong = g.puzzle.solution[i] % 9 + 1;
      app.tapCell(i);
      app.tapDigit(wrong);
      final snapshot = [for (var k = 0; k < 81; k++) if (k != i && g.values[k] != 0) (k, g.values[k])];
      expect(app.hint(), HintResult.filled);
      expect(g.values[i], g.puzzle.solution[i]);
      for (final (k, v) in snapshot) {
        expect(g.values[k], v);
      }
    });

    test('a solved puzzle offers no hint and charges nothing', () async {
      final app = await playing(coins: 50);
      final g = app.game!;
      for (var i = 0; i < 81; i++) {
        g.values[i] = g.puzzle.solution[i];
      }
      g.solved = true;
      expect(app.hint(), HintResult.unavailable);
      expect(app.coins, 50);
    });

    test('a new puzzle resets the hint counter but keeps the coins', () async {
      final app = await playing(coins: 50);
      app.hint();
      app.hint();
      expect(app.hintsUsed, 2);
      await app.startNewGame(Difficulty.beginner);
      expect(app.hintsUsed, 0);
      expect(app.hintCoinsSpent, 0);
      expect(app.coins, 30);
    });

    test('rapid taps: each tap is one charge and one correct number', () async {
      final app = await playing(coins: 25);
      final before = empties(app);
      for (var i = 0; i < 5; i++) {
        app.hint();
      }
      expect(app.coins, 5);
      expect(empties(app), before - 2);
      expect(app.wallet.history.where((t) => t.type == CoinTxType.hint).length, 2);
      final g = app.game!;
      for (var i = 0; i < 81; i++) {
        if (g.values[i] != 0) expect(g.values[i], g.puzzle.solution[i]);
      }
    });
  });

  group('rewarded ad', () {
    Future<AppState> withAd(Mode m, {int coins = 0}) async {
      final app = await freshApp({'coins': coins, 'coinWelcomeBonusGiven': true});
      app.ads = RewardedAds(FakeBackend(m));
      await app.ads!.start();
      return app;
    }

    test('a watched ad adds 10', () async {
      final app = await withAd(Mode.complete);
      expect(await app.watchAd(), AdOutcome.rewarded);
      expect(app.coins, 10);
      expect(app.wallet.history.first.type, CoinTxType.rewardedAd);
    });

    test('closing the ad adds nothing', () async {
      final app = await withAd(Mode.closeEarly);
      expect(await app.watchAd(), AdOutcome.closedEarly);
      expect(app.coins, 0);
    });

    test('a failed ad adds nothing', () async {
      final app = await withAd(Mode.failShow);
      expect(await app.watchAd(), AdOutcome.failed);
      expect(app.coins, 0);
    });

    test('a duplicate reward callback adds only 10', () async {
      final app = await withAd(Mode.doubleReward);
      await app.watchAd();
      expect(app.coins, 10);
      expect(app.wallet.history.where((t) => t.type == CoinTxType.rewardedAd).length, 1);
    });

    test('two taps on Watch Ad at once give one reward', () async {
      final app = await withAd(Mode.complete);
      final r = await Future.wait([app.watchAd(), app.watchAd()]);
      expect(r.where((o) => o == AdOutcome.rewarded).length, 1);
      expect(app.coins, 10);
    });

    test('after the ad, the blocked hint can be used', () async {
      final app = await withAd(Mode.complete, coins: 5);
      await app.startNewGame(Difficulty.beginner);
      expect(app.hint(), HintResult.needCoins);
      await app.watchAd();
      expect(app.coins, 15);
      expect(app.hint(), HintResult.filled);
      expect(app.coins, 5);
    });

    test('watch video instead: a full video reveals one number, coins unchanged', () async {
      final app = await withAd(Mode.complete, coins: 30);
      await app.startNewGame(Difficulty.beginner);
      final g = app.game!;
      final filledBefore = g.filledByPlayer;
      app.pause(); // the ad covering the app pauses the game
      expect(await app.watchAdForHint(), AdOutcome.rewarded);
      expect(app.paused, isFalse);
      expect(app.coins, 30);
      expect(g.hintsUsed, 1);
      expect(g.filledByPlayer, filledBefore + 1);
      expect(app.wallet.history.where((t) => t.type == CoinTxType.rewardedAd), isEmpty);
    });

    test('watch video instead works with 0 coins', () async {
      final app = await withAd(Mode.complete, coins: 0);
      await app.startNewGame(Difficulty.beginner);
      expect(await app.watchAdForHint(), AdOutcome.rewarded);
      expect(app.game!.hintsUsed, 1);
      expect(app.coins, 0);
    });

    test('closing the hint video early gives no hint and no coins', () async {
      final app = await withAd(Mode.closeEarly, coins: 30);
      await app.startNewGame(Difficulty.beginner);
      expect(await app.watchAdForHint(), AdOutcome.closedEarly);
      expect(app.game!.hintsUsed, 0);
      expect(app.coins, 30);
    });

    test('a hint is offered only when one can be given', () async {
      final app = await withAd(Mode.complete, coins: 30);
      expect(app.canHint, isFalse); // no game
      await app.startNewGame(Difficulty.beginner);
      expect(app.canHint, isTrue);
      app.pause();
      expect(app.canHint, isFalse);
    });
  });

  group('only a rewarded ad adds coins', () {
    /// Plays the current puzzle to the end through the normal input path.
    Future<void> solve(AppState app) async {
      final g = app.game!;
      app.settings.reduceMotion = true;
      for (var i = 0; i < 81; i++) {
        if (g.values[i] == g.puzzle.solution[i]) continue;
        app.tapCell(i);
        app.tapDigit(g.puzzle.solution[i]);
      }
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(app.screen, AppScreen.solved);
    }

    test('solving a puzzle adds 0, also with a new best time', () async {
      final app = await playing(coins: 55);
      for (var round = 0; round < 3; round++) {
        app.pause(); // the stopwatch restarts from this time on resume
        app.game!.elapsedMs = 90000 - round * 20000; // faster every time
        app.resume();
        await solve(app);
        expect(app.lastResult!.newBest, isTrue);
        expect(app.coins, 55);
        expect(app.coinsShown, 55);
        await app.startNewGame(Difficulty.beginner);
      }
      expect(app.wallet.history, isEmpty);
      expect((await restart()).coins, 55);
    });

    test('solving and then a full-page ad adds 0', () async {
      final app = await playing(coins: 55);
      final fake = FakeInterstitial();
      app.interstitial = InterstitialAds(fake);
      app.adNoticeDelay = Duration.zero;
      await app.interstitial!.start();
      await solve(app);
      await app.leaveSolved(app.nextPuzzle);
      expect(fake.shows, 1);
      expect(app.screen, AppScreen.game); // the normal flow continues
      expect(app.coins, 55);
      expect((await restart()).coins, 55);
    });

    test('new game, new level, daily and restart add 0', () async {
      final app = await playing(coins: 55);
      for (final d in [Difficulty.beginner, Difficulty.easy, Difficulty.medium]) {
        await app.startNewGame(d);
        expect(app.coins, 55);
      }
      await app.startDaily(DateTime.now());
      app.restart();
      expect(app.coins, 55);
      expect(app.wallet.history, isEmpty);
    });

    test('the wallet refuses a puzzle reward', () async {
      final app = await playing(coins: 55);
      expect(app.wallet.credit(20, CoinTxType.puzzleReward), isNull);
      expect(app.coins, 55);
    });

    test('55 -> rewarded ad -> 65 -> second ad -> 75, kept after a restart', () async {
      final app = await playing(coins: 55);
      app.ads = RewardedAds(FakeBackend(Mode.complete));
      await app.ads!.start();
      await app.watchAd();
      expect(app.coins, 65);
      await Future<void>.delayed(Duration.zero);
      await app.watchAd();
      expect(app.coins, 75);
      expect((await restart()).coins, 75);
    });

    test('a reward event after the ad is over adds 0', () async {
      final app = await playing(coins: 55);
      final b = FakeBackend(Mode.lateReward);
      app.ads = RewardedAds(b);
      await app.ads!.start();
      expect(await app.watchAd(), AdOutcome.closedEarly);
      b.lateEvent!();
      expect(app.coins, 55);
    });

    test('an error after AdMob confirmed the reward still adds 10', () async {
      final app = await playing(coins: 55);
      app.ads = RewardedAds(FakeBackend(Mode.rewardThenError));
      await app.ads!.start();
      expect(await app.watchAd(), AdOutcome.rewarded);
      expect(app.coins, 65);
    });
  });
}
