import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Ad configuration for "Sudoku Classic Puzzle 2D".
///
/// Release builds (Play Store APK / AAB) use the real AdMob ad units.
/// Debug builds (`flutter run`) use Google's official test units, so
/// developers can never click their own live ads by mistake.
/// The AdMob App ID lives in android/admob.properties.
class AdConfig {
  static const bool live = kReleaseMode;

  /// Rewarded ad: "Watch Ad" (+10 coins) and the free hint video.
  static const rewardedUnitId =
      live ? 'ca-app-pub-7687233197856980/8207465833' : 'ca-app-pub-3940256099942544/5224354917';

  /// Full-page (interstitial) ad shown after a completed puzzle. Gives no coins.
  static const interstitialUnitId =
      live ? 'ca-app-pub-7687233197856980/2408344242' : 'ca-app-pub-3940256099942544/1033173712';

  /// Banner at the bottom of every screen except the launch splash.
  static const bannerUnitId =
      live ? 'ca-app-pub-7687233197856980/2691415270' : 'ca-app-pub-3940256099942544/6300978111';

  /// Hashed IDs of the team's own phones: AdMob serves them test ads even in
  /// release builds, so testing never counts as invalid clicks.
  static const testDeviceIds = <String>[
    '9A755EB38BEE6301C666E8BD719F3CF3', // Samsung Galaxy A23 (SM-A236E), team test phone
  ];

  /// Show the full-page ad after every N completed puzzles (1 = every puzzle).
  /// Raise it if Google Play finds the ads too frequent (Families policy).
  static const interstitialEvery = 1;

  /// How long the "Advertisement" notice shows before a full-page ad, so a
  /// child knows the next screen is an ad and not the game.
  static const adNoticeMs = 1600;

  /// Coins granted for one fully watched rewarded ad.
  static const rewardCoins = 10;
}

/// Writes the AdMob error to the device log (`adb logcat -s flutter`), so
/// "no ad" can be explained: 0 internal, 1 invalid request, 2 network, 3 no fill.
void logAdError(String type, LoadAdError e) =>
    debugPrint('AdMob $type failed to load: code=${e.code} domain=${e.domain} ${e.message}');

enum AdStatus { loading, ready, showing, unavailable }

enum AdOutcome {
  /// The ad was watched to the end and the reward callback fired.
  rewarded,

  /// The ad was closed before the reward was earned.
  closedEarly,

  /// No ad was ready, or it failed to show.
  failed,
}

/// The ad network behind [RewardedAds]; swapped for a fake in tests.
abstract class RewardedBackend {
  Future<void> initialize();

  /// Loads one ad; returns true when it is ready to show.
  Future<bool> load();

  /// Shows the loaded ad. Calls [onEarned] when the SDK reports the reward.
  /// Completes when the ad is closed: true if it was shown, false if it failed.
  Future<bool> show({required void Function() onEarned});
}

/// Keeps one rewarded ad preloaded, retries with back-off when offline, and
/// guarantees the reward callback runs at most once per ad.
class RewardedAds extends ChangeNotifier {
  RewardedAds(this.backend);

  final RewardedBackend backend;
  AdStatus status = AdStatus.loading;
  Timer? _retryTimer;
  int _failures = 0;
  bool _started = false;
  static const _backoff = [10, 30, 60, 120];

  bool get isReady => status == AdStatus.ready;

  Future<void> start() async {
    if (_started) return;
    _started = true;
    try {
      await backend.initialize();
    } catch (_) {}
    await _load();
  }

  void _set(AdStatus s) {
    status = s;
    notifyListeners();
  }

  Future<void> _load() async {
    _retryTimer?.cancel();
    _set(AdStatus.loading);
    var ok = false;
    try {
      ok = await backend.load();
    } catch (_) {}
    if (status == AdStatus.showing) return;
    if (ok) {
      _failures = 0;
      _set(AdStatus.ready);
    } else {
      _set(AdStatus.unavailable);
      final wait = _backoff[_failures.clamp(0, _backoff.length - 1)];
      _failures++;
      _retryTimer = Timer(Duration(seconds: wait), _load);
    }
  }

  /// Try again immediately (for example when the player taps the button).
  void retryNow() {
    if (_started && status == AdStatus.unavailable) _load();
  }

  /// Shows the ad. [onReward] runs at most once, and only if the SDK confirms
  /// the ad was watched to the end.
  Future<AdOutcome> show({required void Function() onReward}) async {
    if (status != AdStatus.ready) return AdOutcome.failed;
    _set(AdStatus.showing);
    var earned = false;
    var shown = false;
    var finished = false;
    try {
      shown = await backend.show(
        onEarned: () {
          // Ignore repeats, and stale events from an ad that is already over.
          if (earned || finished) return;
          earned = true;
          onReward();
        },
      );
    } catch (_) {}
    finished = true;
    status = AdStatus.loading;
    unawaited(_load()); // preload the next one
    if (earned) return AdOutcome.rewarded;
    return shown ? AdOutcome.closedEarly : AdOutcome.failed;
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    super.dispose();
  }
}

Future<void>? _mobileAdsInit;

/// Initialises AdMob once for all ad types (child-directed, G-rated).
/// A failed start is forgotten, so the next ad request tries again.
Future<void> initMobileAds() => _mobileAdsInit ??= AdMobRewardedBackend._init().catchError((Object e) {
  _mobileAdsInit = null;
  debugPrint('AdMob failed to start: $e');
  throw e;
});

/// Google AdMob implementation, configured for a children's audience:
/// child-directed treatment, under-age-of-consent and G-rated ads only.
class AdMobRewardedBackend implements RewardedBackend {
  RewardedAd? _ad;

  @override
  Future<void> initialize() => initMobileAds();

  static Future<void> _init() async {
    await MobileAds.instance.updateRequestConfiguration(
      RequestConfiguration(
        tagForChildDirectedTreatment: TagForChildDirectedTreatment.yes,
        tagForUnderAgeOfConsent: TagForUnderAgeOfConsent.yes,
        maxAdContentRating: MaxAdContentRating.g,
        testDeviceIds: AdConfig.testDeviceIds,
      ),
    );
    await MobileAds.instance.initialize();
  }

  @override
  Future<bool> load() {
    final done = Completer<bool>();
    RewardedAd.load(
      adUnitId: AdConfig.rewardedUnitId,
      request: const AdRequest(nonPersonalizedAds: true),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _ad?.dispose();
          _ad = ad;
          if (!done.isCompleted) done.complete(true);
        },
        onAdFailedToLoad: (error) {
          logAdError('rewarded', error);
          if (!done.isCompleted) done.complete(false);
        },
      ),
    ).catchError((_) {
      if (!done.isCompleted) done.complete(false);
    });
    return done.future.timeout(const Duration(seconds: 30), onTimeout: () => false);
  }

  @override
  Future<bool> show({required void Function() onEarned}) async {
    final ad = _ad;
    if (ad == null) return false;
    _ad = null;
    final done = Completer<bool>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (a) {
        a.dispose();
        // Give a late reward event a moment to arrive before reporting.
        Future.delayed(const Duration(milliseconds: 300), () {
          if (!done.isCompleted) done.complete(true);
        });
      },
      onAdFailedToShowFullScreenContent: (a, error) {
        a.dispose();
        if (!done.isCompleted) done.complete(false);
      },
    );
    try {
      await ad.show(onUserEarnedReward: (_, _) => onEarned());
    } catch (_) {
      ad.dispose();
      if (!done.isCompleted) done.complete(false);
    }
    return done.future;
  }
}

/// Network behind [InterstitialAds]; swapped for a fake in tests.
abstract class InterstitialBackend {
  Future<void> initialize();
  Future<bool> load();

  /// Shows the ad; completes when it is closed (true) or failed (false).
  Future<bool> show();
}

/// Keeps one full-page ad preloaded. It never grants coins.
class InterstitialAds {
  InterstitialAds(this.backend);

  final InterstitialBackend backend;
  bool _ready = false, _loading = false, _started = false;
  Timer? _retry;
  int _failures = 0;

  bool get isReady => _ready;

  Future<void> start() async {
    if (_started) return;
    _started = true;
    try {
      await backend.initialize();
    } catch (_) {}
    await _load();
  }

  Future<void> _load() async {
    if (_loading || _ready) return;
    _loading = true;
    _retry?.cancel();
    var ok = false;
    try {
      ok = await backend.load();
    } catch (_) {}
    _loading = false;
    _ready = ok;
    if (!ok) {
      final wait = const [15, 30, 60, 120][_failures.clamp(0, 3)];
      _failures++;
      _retry = Timer(Duration(seconds: wait), _load);
    } else {
      _failures = 0;
    }
  }

  /// Shows the ad if one is ready; returns when it is closed. No reward.
  Future<bool> show() async {
    if (!_ready) {
      unawaited(_load());
      return false;
    }
    _ready = false;
    var shown = false;
    try {
      shown = await backend.show();
    } catch (_) {}
    unawaited(_load());
    return shown;
  }
}

class AdMobInterstitialBackend implements InterstitialBackend {
  InterstitialAd? _ad;

  @override
  Future<void> initialize() => initMobileAds();

  @override
  Future<bool> load() {
    final done = Completer<bool>();
    InterstitialAd.load(
      adUnitId: AdConfig.interstitialUnitId,
      request: const AdRequest(nonPersonalizedAds: true),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _ad?.dispose();
          _ad = ad;
          if (!done.isCompleted) done.complete(true);
        },
        onAdFailedToLoad: (error) {
          logAdError('full-page', error);
          if (!done.isCompleted) done.complete(false);
        },
      ),
    ).catchError((_) {
      if (!done.isCompleted) done.complete(false);
    });
    return done.future.timeout(const Duration(seconds: 30), onTimeout: () => false);
  }

  @override
  Future<bool> show() async {
    final ad = _ad;
    if (ad == null) return false;
    _ad = null;
    final done = Completer<bool>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (a) {
        a.dispose();
        if (!done.isCompleted) done.complete(true);
      },
      onAdFailedToShowFullScreenContent: (a, error) {
        a.dispose();
        if (!done.isCompleted) done.complete(false);
      },
    );
    try {
      await ad.show();
    } catch (_) {
      ad.dispose();
      if (!done.isCompleted) done.complete(false);
    }
    return done.future;
  }
}
