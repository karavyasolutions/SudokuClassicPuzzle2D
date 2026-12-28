import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sudoku_game/ads/rewarded_ads.dart';
import 'package:sudoku_game/data/app_state.dart';

enum Mode { complete, closeEarly, failShow, doubleReward, lateReward, rewardThenError, noFill }

class FakeBackend implements RewardedBackend {
  FakeBackend(this.mode);

  Mode mode;
  int loads = 0;
  void Function()? lateEvent;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> load() async {
    loads++;
    return mode != Mode.noFill;
  }

  @override
  Future<bool> show({required void Function() onEarned}) async {
    switch (mode) {
      case Mode.complete:
        onEarned();
        return true;
      case Mode.doubleReward:
        onEarned();
        onEarned(); // a buggy network sending the event twice
        return true;
      case Mode.closeEarly:
        return true;
      case Mode.lateReward: // a stale event, long after the ad was closed
        lateEvent = onEarned;
        return true;
      case Mode.rewardThenError:
        onEarned();
        throw Exception('playback error after the reward');
      case Mode.failShow:
      case Mode.noFill:
        return false;
    }
  }
}

Future<AppState> makeApp(FakeBackend b) async {
  SharedPreferences.setMockInitialValues({});
  final app = AppState();
  await app.load();
  app.ads = RewardedAds(b);
  await app.ads!.start();
  return app;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  interstitialTests();

  test('a fully watched ad gives exactly 10 coins and they are saved', () async {
    final app = await makeApp(FakeBackend(Mode.complete));
    expect(app.ads!.isReady, isTrue);
    final out = await app.watchAd();
    expect(out, AdOutcome.rewarded);
    expect(app.coins, 60); // 50 welcome bonus + 10
    expect(app.adCoinsEarned, 10);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('coins'), 60);
    // Coins are credited at once but the wallet counts up as they land.
    expect(app.coinsInFlight, 10);
    app.landCoins(4);
    expect(app.coinsShown, 54);
    app.landCoins(6);
    expect(app.coinsShown, 60);
  });

  test('the reward is granted only once even if the event repeats', () async {
    final app = await makeApp(FakeBackend(Mode.doubleReward));
    await app.watchAd();
    expect(app.coins, 60);
  });

  test('closing the ad early gives nothing', () async {
    final app = await makeApp(FakeBackend(Mode.closeEarly));
    expect(await app.watchAd(), AdOutcome.closedEarly);
    expect(app.coins, 50);
  });

  test('an ad that fails to show gives nothing', () async {
    final app = await makeApp(FakeBackend(Mode.failShow));
    expect(await app.watchAd(), AdOutcome.failed);
    expect(app.coins, 50);
  });

  test('no ad available (offline) gives nothing', () async {
    final app = await makeApp(FakeBackend(Mode.noFill));
    expect(app.ads!.status, AdStatus.unavailable);
    expect(await app.watchAd(), AdOutcome.failed);
    expect(app.coins, 50);
    app.ads!.dispose();
  });

  test('each completed ad adds 10 and the next ad is preloaded', () async {
    final b = FakeBackend(Mode.complete);
    final app = await makeApp(b);
    await app.watchAd();
    await Future<void>.delayed(Duration.zero);
    expect(app.ads!.isReady, isTrue);
    await app.watchAd();
    expect(app.coins, 70);
    expect(b.loads, greaterThanOrEqualTo(3));
  });
}

class FakeInterstitial implements InterstitialBackend {
  FakeInterstitial({this.fill = true});

  bool fill;
  int shows = 0;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> load() async => fill;

  @override
  Future<bool> show() async {
    shows++;
    return true;
  }
}

Future<(AppState, FakeInterstitial)> solvedApp({bool fill = true}) async {
  SharedPreferences.setMockInitialValues({'coins': 25, 'coinWelcomeBonusGiven': true});
  final app = AppState();
  await app.load();
  final fake = FakeInterstitial(fill: fill);
  app.interstitial = InterstitialAds(fake);
  await app.interstitial!.start();
  app.adNoticeDelay = Duration.zero;
  app.push(AppScreen.solved);
  return (app, fake);
}

void interstitialTests() {
  test('full-page ad plays after a completed puzzle and gives no coins', () async {
    final (app, fake) = await solvedApp();
    app.winsSinceAd = AdConfig.interstitialEvery;
    var went = false;
    await app.leaveSolved(() => went = true);
    expect(fake.shows, 1);
    expect(went, isTrue);
    expect(app.coins, 25); // unchanged
    expect(app.winsSinceAd, 0);
  });

  test('no full-page ad before ${AdConfig.interstitialEvery} completed puzzles', () async {
    final (app, fake) = await solvedApp();
    app.winsSinceAd = AdConfig.interstitialEvery - 1;
    var went = false;
    await app.leaveSolved(() => went = true);
    expect(fake.shows, 0);
    expect(went, isTrue);
  });

  test('offline: no full-page ad, the player continues straight away', () async {
    final (app, fake) = await solvedApp(fill: false);
    app.winsSinceAd = AdConfig.interstitialEvery;
    var went = false;
    await app.leaveSolved(() => went = true);
    expect(fake.shows, 0);
    expect(went, isTrue);
    expect(app.coins, 25);
  });
}
