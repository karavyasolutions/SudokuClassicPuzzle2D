import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'ads/banner_ad.dart';
import 'ads/rewarded_ads.dart';
import 'data/app_state.dart';
import 'ui/coins.dart';
import 'ui/screens/daily.dart';
import 'ui/screens/game.dart';
import 'ui/screens/how_to.dart';
import 'ui/screens/menu.dart';
import 'ui/screens/new_game.dart';
import 'ui/screens/privacy.dart';
import 'ui/screens/settings.dart';
import 'ui/screens/solved.dart';
import 'ui/screens/splash.dart';
import 'ui/screens/stats.dart';
import 'ui/theme.dart';
import 'ui/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Firebase (android/app/google-services.json). The game never depends on it:
  // if it cannot start, the app still runs normally.
  try {
    await Firebase.initializeApp();
  } catch (_) {}
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final state = AppState()
    ..ads = RewardedAds(AdMobRewardedBackend())
    ..interstitial = InterstitialAds(AdMobInterstitialBackend())
    ..bannerAds = true;
  runApp(SudokuApp(state: state));
  // Ads start in the background and never block the game (PDF: launch flow).
  Future.delayed(const Duration(seconds: 2), () {
    state.ads?.start();
    state.interstitial?.start();
  });
}

class SudokuApp extends StatefulWidget {
  const SudokuApp({super.key, required this.state});

  final AppState state;

  @override
  State<SudokuApp> createState() => _SudokuAppState();
}

class _SudokuAppState extends State<SudokuApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => widget.state.onAppLifecycle(state);

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: widget.state,
      child: MaterialApp(
        title: 'Sudoku Classic Puzzle 2D',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          fontFamily: 'Nunito',
          colorScheme: ColorScheme.fromSeed(seedColor: Brand.sudokuBlue),
        ),
        home: const RootView(),
      ),
    );
  }
}

class RootView extends StatefulWidget {
  const RootView({super.key});

  @override
  State<RootView> createState() => _RootViewState();
}

class _RootViewState extends State<RootView> {
  int _seenToast = 0;
  DateTime? _lastBack;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    if (app.toastId != _seenToast) {
      _seenToast = app.toastId;
      final msg = app.toast;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || msg == null) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(msg, style: nunito(16, weight: 800, color: Colors.white)),
              behavior: SnackBarBehavior.floating,
              backgroundColor: Brand.ink,
              duration: const Duration(milliseconds: 1600),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
          );
      });
    }
    final dark = app.settings.darkTheme;
    SystemChrome.setSystemUIOverlayStyle(
      (dark || app.screen == AppScreen.splash) ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (app.back()) return;
        final now = DateTime.now();
        if (_lastBack != null && now.difference(_lastBack!) < const Duration(seconds: 2)) {
          SystemNavigator.pop();
        } else {
          _lastBack = now;
          app.showToast('Press back again to exit');
        }
      },
      child: Scaffold(
        backgroundColor: dark ? Chrome.night.bgBottom : Chrome.light.bgTop,
        body: Stack(
          children: [
            Positioned.fill(
              child: BannerFrame(
                show: app.screen != AppScreen.splash,
                child: AnimatedSwitcher(
                  duration: Duration(milliseconds: app.settings.reduceMotion ? 0 : 260),
                  switchInCurve: Curves.easeOutCubic,
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: ScaleTransition(scale: Tween(begin: 0.97, end: 1.0).animate(anim), child: child),
                  ),
                  child: KeyedSubtree(key: ValueKey(app.screen), child: _screen(app.screen)),
                ),
              ),
            ),
            if (app.generating) const _Building(),
            if (app.adNotice) const Positioned.fill(child: AdNoticeOverlay()),
            const Positioned.fill(child: CoinFlightLayer()),
          ],
        ),
      ),
    );
  }

  Widget _screen(AppScreen s) => switch (s) {
    AppScreen.splash => const SplashScreen(),
    AppScreen.menu => const MenuScreen(),
    AppScreen.newGame => const NewGameScreen(),
    AppScreen.howTo => const HowToScreen(),
    AppScreen.game => const GameScreen(),
    AppScreen.solved => const SolvedScreen(),
    AppScreen.daily => const DailyScreen(),
    AppScreen.stats => const StatsScreen(),
    AppScreen.settings => const SettingsScreen(),
    AppScreen.privacy => const PrivacyScreen(),
  };
}

class _Building extends StatelessWidget {
  const _Building();

  @override
  Widget build(BuildContext context) {
    final ch = chromeOf(context);
    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black38,
        child: Center(
          child: SizedBox(
            width: 260,
            child: Panel(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 6),
                  const CircularProgressIndicator(color: Brand.sudokuBlue, strokeWidth: 5),
                  const SizedBox(height: 16),
                  Text('Building your puzzle...', style: nunito(18, weight: 800, color: ch.ink)),
                  const SizedBox(height: 4),
                  Text(
                    'Checking it has exactly one answer',
                    textAlign: TextAlign.center,
                    style: nunito(13, weight: 600, color: ch.sub),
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
