import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ads/rewarded_ads.dart';
import '../audio/sfx.dart';
import '../engine/board.dart';
import '../engine/generator.dart';
import '../engine/hints.dart';
import 'coin_wallet.dart';
import 'models.dart';

enum AppScreen { splash, menu, newGame, howTo, game, solved, daily, stats, settings, privacy }

/// What happened when the player tapped Hint.
enum HintResult {
  /// The correct number was revealed and [CoinRules.hintCost] coins were spent.
  filled,

  /// Fewer than [CoinRules.hintCost] coins: nothing happened.
  needCoins,

  /// No game, game over, paused, solved, or no cell to reveal: nothing spent.
  unavailable,
}
const int kMistakeLimit = 3;
const int kExpertUnlock = 5;

/// Single source of truth for the whole app. Every change is saved locally
/// (offline-first; no personal data ever leaves the device).
class AppState extends ChangeNotifier {
  late SharedPreferences _prefs;
  bool _prefsReady = false;
  Settings settings = Settings();
  final sfx = Sfx.instance;

  // ----------------------------------------------------------------- navigation
  final List<AppScreen> _stack = [AppScreen.splash];
  AppScreen get screen => _stack.last;
  List<AppScreen> get stack => List.unmodifiable(_stack);

  /// When How To Play is opened as the first-run gate it starts a Beginner game.
  bool howToStartsGame = false;

  void push(AppScreen s) {
    _stack.add(s);
    notifyListeners();
  }

  void replace(AppScreen s) {
    _stack.removeLast();
    _stack.add(s);
    notifyListeners();
  }

  void goHome() {
    _stopTimer();
    _stack
      ..clear()
      ..add(AppScreen.menu);
    sfx.duck(false);
    notifyListeners();
  }

  /// Android Back: one screen back. Returns false when the app may exit.
  bool back() {
    switch (screen) {
      case AppScreen.splash:
        return true;
      case AppScreen.menu:
        return false;
      case AppScreen.game:
        if (gameOver) return true;
        if (paused) {
          resume();
        } else {
          pause();
        }
        return true;
      case AppScreen.solved:
        leaveSolved(goHome);
        return true;
      default:
        if (_stack.length > 1) {
          _stack.removeLast();
          notifyListeners();
        } else {
          goHome();
        }
        return true;
    }
  }

  // ---------------------------------------------------------------- persistent
  GameState? game;
  List<GameRecord> records = [];
  /// Coin balance + history (welcome bonus, hints, rewarded ads, puzzles).
  CoinWallet? _wallet;
  CoinWallet get wallet => _wallet!;

  /// Current coin balance (0 until [load] has run).
  int get coins => _wallet?.balance ?? 0;
  Set<String> dailySolved = {};

  // ------------------------------------------------------------ coins & ads
  /// Rewarded ads (null when ads are not available, e.g. in tests).
  RewardedAds? ads;

  /// Full-page ads after completed puzzles (null in tests). Never gives coins.
  InterstitialAds? interstitial;
  @visibleForTesting
  int winsSinceAd = 0;
  bool _showingInterstitial = false;

  /// Coins already credited (and saved) but still flying to the wallet chip.
  int coinsInFlight = 0;
  int coinFlyId = 0, coinFlyAmount = 0, coinBumpId = 0;
  Offset? coinFlyFrom;

  /// Where the visible coin chip is (set by the chip itself), in global coordinates.
  Offset? Function()? coinTargetLocator;

  /// The number the wallet chip shows; it counts up as coins land.
  int get coinsShown => max(0, coins - coinsInFlight);

  /// Total coins earned from rewarded ads (kept for the record).
  int adCoinsEarned = 0;
  bool _adBusy = false;

  /// Show the banner on the game screen (off in tests: no ad SDK there).
  bool bannerAds = false;

  /// True while the "Advertisement coming up" notice is on screen.
  bool adNotice = false;
  @visibleForTesting
  Duration adNoticeDelay = const Duration(milliseconds: AdConfig.adNoticeMs);
  bool howToSeen = false;
  final Map<Difficulty, List<Puzzle>> _pool = {for (final d in Difficulty.values) d: []};
  final Map<String, Puzzle> _dailyCache = {};

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    _prefsReady = true;
    // Loaded first and outside the try below: the balance must always load.
    _wallet = CoinWallet(_prefs)..load();
    try {
      final s = _prefs.getString('settings');
      if (s != null) settings = Settings.fromJson(jsonDecode(s) as Map<String, dynamic>);
      final g = _prefs.getString('game');
      if (g != null) {
        game = GameState.fromJson(jsonDecode(g) as Map<String, dynamic>);
        if (game!.solved) game = null;
      }
      final r = _prefs.getString('records');
      if (r != null) {
        records = [for (final x in jsonDecode(r) as List) GameRecord.fromJson((x as Map).cast<String, dynamic>())];
      }
      adCoinsEarned = _prefs.getInt('adCoins') ?? 0;
      dailySolved = (_prefs.getStringList('dailySolved') ?? []).toSet();
      howToSeen = _prefs.getBool('howToSeen') ?? false;
      final p = _prefs.getString('pool');
      if (p != null) {
        final m = jsonDecode(p) as Map<String, dynamic>;
        for (final d in Difficulty.values) {
          _pool[d] = [for (final x in (m[d.name] as List? ?? [])) Puzzle.fromJson((x as Map).cast<String, dynamic>())];
        }
      }
      final dc = _prefs.getString('dailyCache');
      if (dc != null) {
        (jsonDecode(dc) as Map<String, dynamic>).forEach((k, v) {
          _dailyCache[k] = Puzzle.fromJson((v as Map).cast<String, dynamic>());
        });
      }
    } catch (_) {
      // Corrupt data must never crash the game; start fresh instead.
    }
    _applySoundSettings();
    unawaited(_refillPool());
  }

  void _applySoundSettings() {
    sfx.soundOn = settings.sound;
    sfx.hapticsOn = settings.haptics;
    sfx.musicOn = settings.music;
  }

  void saveSettings() {
    _applySoundSettings();
    _prefs.setString('settings', jsonEncode(settings.toJson()));
    notifyListeners();
  }

  void _saveGame() {
    if (!_prefsReady) return; // e.g. the app was paused before load() finished
    if (game == null) {
      _prefs.remove('game');
    } else {
      _prefs.setString('game', jsonEncode(game!.toJson()));
    }
  }

  void _saveRecords() {
    if (records.length > 2000) records = records.sublist(records.length - 2000);
    _prefs.setString('records', jsonEncode([for (final r in records) r.toJson()]));
  }

  void _savePool() {
    _prefs.setString(
      'pool',
      jsonEncode({
        for (final d in Difficulty.values) d.name: [for (final p in _pool[d]!) p.toJson()],
      }),
    );
  }

  void markHowToSeen() {
    howToSeen = true;
    _prefs.setBool('howToSeen', true);
  }

  // ------------------------------------------------------------- puzzle supply
  bool _refilling = false;

  Future<void> _refillPool() async {
    if (_refilling) return;
    _refilling = true;
    try {
      for (var round = 0; round < 2; round++) {
        for (final d in Difficulty.values) {
          if (_pool[d]!.length > round) continue;
          final j = await compute(generateInIsolate, {'d': d.name});
          _pool[d]!.add(Puzzle.fromJson(j));
          _savePool();
        }
      }
    } catch (_) {
    } finally {
      _refilling = false;
    }
  }

  bool generating = false;

  Future<Puzzle> _takePuzzle(Difficulty d) async {
    Puzzle p;
    if (_pool[d]!.isNotEmpty) {
      p = _pool[d]!.removeAt(0);
      _savePool();
    } else {
      generating = true;
      notifyListeners();
      p = Puzzle.fromJson(await compute(generateInIsolate, {'d': d.name}));
      generating = false;
    }
    unawaited(_refillPool());
    return p;
  }

  static Difficulty dailyDifficulty(DateTime day) {
    switch (day.weekday) {
      case DateTime.monday:
      case DateTime.tuesday:
        return Difficulty.easy;
      case DateTime.wednesday:
      case DateTime.thursday:
        return Difficulty.medium;
      default:
        return Difficulty.hard;
    }
  }

  /// Same puzzle for every player: the generator is seeded with the date.
  Future<Puzzle> _dailyPuzzle(DateTime day) async {
    final key = dayKey(day);
    final cached = _dailyCache[key];
    if (cached != null) return cached;
    generating = true;
    notifyListeners();
    final seed = day.year * 10000 + day.month * 100 + day.day;
    final j = await compute(generateInIsolate, {
      'd': dailyDifficulty(day).name,
      'seed': seed,
      'attempts': 120,
      'k': key,
    });
    generating = false;
    final p = Puzzle.fromJson(j);
    _dailyCache[key] = p;
    if (_dailyCache.length > 60) _dailyCache.remove(_dailyCache.keys.first);
    _prefs.setString('dailyCache', jsonEncode({for (final e in _dailyCache.entries) e.key: e.value.toJson()}));
    return p;
  }

  // --------------------------------------------------------------- game state
  int selected = -1;
  bool notesMode = false;
  int activeDigit = 0; // tap-number-first mode
  int peekDigit = 0; // long-press highlight
  bool paused = false;
  bool gameOver = false;
  String? toast;
  int toastId = 0;

  // Animation events.
  int popCell = -1;
  int popId = 0;
  int shakeCell = -1;
  int shakeId = 0;
  Map<int, int> wave = {};
  int waveId = 0;
  bool celebrating = false;
  SolveResult? lastResult;

  Timer? _timer;
  final Stopwatch _sw = Stopwatch();
  int _baseMs = 0;

  int get elapsedMs => (game?.elapsedMs ?? 0);
  bool get hasSavedGame => game != null && !game!.solved;
  int get hintsUsed => game?.hintsUsed ?? 0;
  int get hintCoinsSpent => hintsUsed * CoinRules.hintCost;
  int get hardSolved => records.where((r) => r.won && r.level == Difficulty.hard).length;
  bool get expertUnlocked => hardSolved >= kExpertUnlock;

  void _startTimer() {
    _timer?.cancel();
    final g = game;
    if (g == null || g.solved) return;
    _baseMs = g.elapsedMs;
    _sw
      ..reset()
      ..start();
    _timer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      final gg = game;
      if (gg == null) return;
      gg.elapsedMs = _baseMs + _sw.elapsedMilliseconds;
      if (_sw.elapsedMilliseconds % 5000 < 500) _saveGame();
      notifyListeners();
    });
  }

  void _stopTimer() {
    if (_timer != null && game != null) {
      game!.elapsedMs = _baseMs + _sw.elapsedMilliseconds;
    }
    _timer?.cancel();
    _timer = null;
    _sw.stop();
    _saveGame();
  }

  void _resetUi() {
    selected = -1;
    notesMode = false;
    activeDigit = 0;
    peekDigit = 0;
    paused = false;
    gameOver = false;
    celebrating = false;
    wave = {};
  }

  Future<void> startNewGame(Difficulty d, {bool replaceTop = false}) async {
    final p = await _takePuzzle(d);
    _beginGame(p, replaceTop: replaceTop);
  }

  Future<void> startDaily(DateTime day) async {
    final p = await _dailyPuzzle(day);
    if (game != null && game!.puzzle.dailyKey == p.dailyKey && !game!.solved) {
      continueGame();
      return;
    }
    _beginGame(p);
  }

  void _beginGame(Puzzle p, {bool replaceTop = false}) {
    _stopTimer();
    if (game != null && !game!.solved) _abandonCurrent();
    game = GameState(p);
    records.add(
      GameRecord(id: game!.recordId, day: dayKey(DateTime.now()), level: p.difficulty, daily: p.dailyKey != null),
    );
    _saveRecords();
    _resetUi();
    _saveGame();
    if (replaceTop) {
      replace(AppScreen.game);
    } else {
      _stack
        ..clear()
        ..addAll([AppScreen.menu, AppScreen.game]);
    }
    sfx.duck(false);
    _startTimer();
    notifyListeners();
  }

  void _abandonCurrent() {
    // The record stays as "not won", which feeds the win rate.
  }

  void continueGame() {
    if (game == null) return;
    _resetUi();
    _stack
      ..clear()
      ..addAll([AppScreen.menu, AppScreen.game]);
    if (game!.hint != null && game!.hintStage == 2) selected = game!.hint!.cell;
    sfx.duck(false);
    if (settings.mistakeLimit && !game!.limitLifted && game!.mistakes >= kMistakeLimit) {
      gameOver = true;
      notifyListeners();
      return;
    }
    _startTimer();
    notifyListeners();
  }

  void pause() {
    if (game == null || paused || game!.solved) return;
    paused = true;
    _stopTimer();
    sfx.duck(true);
    notifyListeners();
  }

  void resume() {
    if (!paused) return;
    paused = false;
    sfx.duck(false);
    _startTimer();
    notifyListeners();
  }

  void restart() {
    final g = game;
    if (g == null) return;
    _stopTimer();
    final fresh = GameState(g.puzzle)..recordId = g.recordId;
    game = fresh;
    _resetUi();
    _saveGame();
    sfx.duck(false);
    _startTimer();
    notifyListeners();
  }

  void leaveToHome() {
    _stopTimer();
    paused = false;
    goHome();
  }

  void onAppLifecycle(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      sfx.appResumed();
      return;
    }
    if (s == AppLifecycleState.inactive || s == AppLifecycleState.paused || s == AppLifecycleState.hidden) {
      sfx.appPaused();
      if (screen == AppScreen.game && game != null && !game!.solved && !celebrating && !gameOver) {
        pause();
      }
      _saveGame();
    }
  }

  // ------------------------------------------------------------ coins & ads

  /// Starts the coin animation: [amount] coins fly from [from] (global position)
  /// to the wallet chip. The coins themselves were already credited.
  void flyCoins(int amount, {Offset? from}) {
    if (amount <= 0) return;
    if (settings.reduceMotion) {
      coinsInFlight = max(0, coinsInFlight - amount);
      coinBumpId++;
      sfx.coin();
      notifyListeners();
      return;
    }
    coinFlyAmount = amount;
    coinFlyFrom = from;
    coinFlyId++;
    notifyListeners();
  }

  /// Called by the coin animation as each coin reaches the wallet.
  void landCoins(int n) {
    coinsInFlight = max(0, coinsInFlight - n);
    coinBumpId++;
    notifyListeners();
  }

  /// Shows any coins still waiting to fly (e.g. the player left the screen early).
  void settleCoins() {
    if (coinsInFlight == 0) return;
    coinsInFlight = 0;
    notifyListeners();
  }

  /// Credits exactly [AdConfig.rewardCoins] for one completed rewarded ad.
  void _grantAdReward() {
    if (wallet.credit(AdConfig.rewardCoins, CoinTxType.rewardedAd) == null) return;
    coinsInFlight += AdConfig.rewardCoins;
    adCoinsEarned += AdConfig.rewardCoins;
    _prefs.setInt('adCoins', adCoinsEarned);
  }

  /// Plays a rewarded ad. Coins are added only when the ad network confirms
  /// the whole ad was watched; closing early or a failure gives nothing.
  Future<AdOutcome> watchAd({Offset? from}) async {
    final outcome = await _playRewarded(onReward: _grantAdReward);
    switch (outcome) {
      case AdOutcome.rewarded:
        sfx.reward();
        showToast('+${AdConfig.rewardCoins} coins! Thanks for watching');
        flyCoins(AdConfig.rewardCoins, from: from);
      case AdOutcome.closedEarly:
        showToast('Watch the whole ad to earn ${AdConfig.rewardCoins} coins');
      case AdOutcome.failed:
        break; // _playRewarded already told the player
    }
    return outcome;
  }

  /// "Watch video instead" in the hint popup: a fully watched rewarded ad
  /// reveals one number for free. It gives NO coins and spends none.
  Future<AdOutcome> watchAdForHint() async {
    var earned = false;
    final outcome = await _playRewarded(onReward: () => earned = true);
    if (outcome == AdOutcome.rewarded && earned) {
      // The ad covered the app, which paused the game: carry on, then hint.
      if (screen == AppScreen.game) resume();
      if (hint(free: true) == HintResult.filled) {
        sfx.reward();
        showToast('Free hint! Thanks for watching');
      }
    } else if (outcome == AdOutcome.closedEarly) {
      showToast('Watch the whole video to get a free hint');
    }
    return outcome;
  }

  /// Shows one rewarded ad; [onReward] runs only when the ad network
  /// confirms it was watched to the end. One ad at a time.
  Future<AdOutcome> _playRewarded({required void Function() onReward}) async {
    final a = ads;
    if (_adBusy) return AdOutcome.failed;
    if (a == null || !a.isReady) {
      sfx.mistake();
      showToast(
        a?.status == AdStatus.loading
            ? 'The ad is still loading - try again in a moment'
            : 'No ad right now. Check the internet and try again.',
      );
      a?.retryNow();
      return AdOutcome.failed;
    }
    _adBusy = true;
    sfx.adOpen();
    try {
      final outcome = await a.show(onReward: onReward);
      if (outcome == AdOutcome.failed) showToast('The ad could not play. Please try again.');
      return outcome;
    } finally {
      _adBusy = false;
    }
  }

  void showToast(String msg) {
    toast = msg;
    toastId++;
    notifyListeners();
  }

  // -------------------------------------------------------------------- input
  bool get _canPlay => game != null && !game!.solved && !paused && !gameOver && !celebrating;

  void tapCell(int i) {
    if (!_canPlay) return;
    peekDigit = 0;
    if (settings.tapNumberFirst && activeDigit != 0) {
      selected = i;
      _place(i, activeDigit);
      return;
    }
    selected = i;
    sfx.tap();
    notifyListeners();
  }

  void tapDigit(int d) {
    if (!_canPlay) return;
    peekDigit = 0;
    if (settings.tapNumberFirst) {
      activeDigit = activeDigit == d ? 0 : d;
      sfx.tap();
      notifyListeners();
      return;
    }
    if (selected < 0) {
      showToast('Tap a cell first, then a number');
      return;
    }
    _place(selected, d);
  }

  void longPressDigit(int d) {
    if (game == null) return;
    peekDigit = peekDigit == d ? 0 : d;
    sfx.press();
    notifyListeners();
  }

  void toggleNotes() {
    if (!_canPlay) return;
    notesMode = !notesMode;
    sfx.tap();
    notifyListeners();
  }

  void _pushUndo() {
    final g = game!;
    g.undo.add(Snapshot(List.of(g.values), List.of(g.notes)));
  }

  void _place(int cell, int d) {
    final g = game!;
    if (g.isGiven(cell)) {
      shakeCell = cell;
      shakeId++;
      sfx.tap();
      notifyListeners();
      return;
    }
    if (notesMode) {
      if (g.values[cell] != 0) {
        showToast('Erase the number first to add notes');
        return;
      }
      _pushUndo();
      g.notes[cell] ^= Board.bit(d);
      sfx.tap();
      _saveGame();
      notifyListeners();
      return;
    }
    if (g.values[cell] == d) return;
    _pushUndo();
    g.values[cell] = d;
    g.notes[cell] = 0;
    g.entries++;
    if (settings.autoRemoveNotes) {
      for (final p in Board.peers[cell]) {
        g.notes[p] &= ~Board.bit(d);
      }
    }
    final wrong = d != g.puzzle.solution[cell];
    // Every wrong entry counts for the stars, even when mistakes are not shown.
    if (wrong) g.mistakes++;
    if (wrong && settings.showMistakes) {
      shakeCell = cell;
      shakeId++;
      sfx.mistake();
      if (settings.mistakeLimit && !g.limitLifted && g.mistakes >= kMistakeLimit) {
        gameOver = true;
        _stopTimer();
      }
    } else {
      popCell = cell;
      popId++;
      sfx.place(d);
    }
    _afterValueChange(cell);
  }

  void _afterValueChange(int cell) {
    final g = game!;
    if (g.hint != null && g.values[g.hint!.cell] == g.hint!.digit) {
      g.hint = null;
      g.hintStage = 0;
    }
    if (g.values[cell] == g.puzzle.solution[cell]) {
      // Completed row / column / box -> ripple wave + chime.
      final done = <int, int>{};
      for (final u in [Board.row[cell], 9 + Board.col[cell], Board.boxUnit(cell)]) {
        final cells = Board.units[u];
        if (cells.every((c) => g.values[c] == g.puzzle.solution[c])) {
          for (final c in cells) {
            final dist = (Board.row[c] - Board.row[cell]).abs() + (Board.col[c] - Board.col[cell]).abs();
            done[c] = done.containsKey(c) ? (done[c]! < dist ? done[c]! : dist) : dist;
          }
        }
      }
      if (done.isNotEmpty && !g.complete) {
        wave = done;
        waveId++;
        sfx.chime();
      }
    }
    if (g.complete) {
      _win();
      return;
    }
    _saveGame();
    notifyListeners();
  }

  void erase() {
    if (!_canPlay || selected < 0) return;
    final g = game!;
    if (g.isGiven(selected)) {
      shakeCell = selected;
      shakeId++;
      showToast('Clue numbers are locked');
      return;
    }
    if (g.values[selected] == 0 && g.notes[selected] == 0) return;
    _pushUndo();
    g.values[selected] = 0;
    g.notes[selected] = 0;
    sfx.tap();
    _saveGame();
    notifyListeners();
  }

  void undo() {
    if (!_canPlay) return;
    final g = game!;
    if (g.undo.isEmpty) {
      showToast('Nothing to undo');
      return;
    }
    final s = g.undo.removeLast();
    g.values = s.values;
    g.notes = s.notes;
    sfx.tap();
    _saveGame();
    notifyListeners();
  }

  /// One tap = one revealed number. Checks the balance, finds a correct
  /// number for an empty (or wrong) cell, fills it in, then takes
  /// [CoinRules.hintCost] coins. Nothing is spent if no hint can be given.
  /// Synchronous, so rapid taps can never share one balance check.
  HintResult hint({bool free = false}) {
    if (!_canPlay) return HintResult.unavailable;
    final g = game!;
    hintBannerHidden = false;
    // A hint bought in an older version and still on screen: finish it free.
    final Hint h;
    final paid = g.hint != null && g.hintStage > 0;
    if (paid) {
      h = g.hint!;
    } else {
      if (!free && !wallet.canAfford(CoinRules.hintCost)) {
        sfx.mistake();
        notifyListeners();
        return HintResult.needCoins;
      }
      final found = _findHint(g);
      if (found == null) {
        showToast('No hint available right now');
        return HintResult.unavailable;
      }
      if (!free && wallet.trySpend(CoinRules.hintCost, CoinTxType.hint) == null) {
        notifyListeners();
        return HintResult.needCoins;
      }
      h = found;
      g.hintsUsed++;
      if (!free) coinBumpId++; // the wallet chip bounces to show the new balance
    }
    _pushUndo();
    g.values[h.cell] = h.digit;
    g.notes[h.cell] = 0;
    if (settings.autoRemoveNotes) {
      for (final p in Board.peers[h.cell]) {
        g.notes[p] &= ~Board.bit(h.digit);
      }
    }
    g.hint = null;
    g.hintStage = 0;
    selected = h.cell;
    popCell = h.cell;
    popId++;
    sfx.sparkle();
    if (!paid && !free) showToast('Hint used: -${CoinRules.hintCost} coins');
    _afterValueChange(h.cell);
    _saveGame();
    notifyListeners();
    return HintResult.filled;
  }

  /// A correct number for an empty or wrong cell, or null if there is none.
  /// Never points at a correct or given number.
  Hint? _findHint(GameState g) {
    if (!Iterable.generate(81).any((i) => g.values[i] != g.puzzle.solution[i])) return null;
    final Hint found;
    try {
      found = HintFinder.find(g.values, g.puzzle.solution);
    } catch (_) {
      return null;
    }
    if (found.digit != g.puzzle.solution[found.cell] ||
        g.puzzle.givens[found.cell] != 0 ||
        g.values[found.cell] == found.digit) {
      return null;
    }
    return found;
  }

  /// A hint bought earlier is still on screen; Hint finishes it for free.
  bool get hintInProgress => game?.hint != null && game!.hintStage > 0;

  /// True when tapping Hint can reveal a number right now (checked before
  /// the hint popup opens, so the player is never asked to pay for nothing).
  bool get canHint => _canPlay && (hintInProgress || _findHint(game!) != null);

  void dismissHint() {
    final g = game;
    if (g == null) return;
    // The hint stays "in progress" so tapping Hint again continues it for free.
    hintBannerHidden = true;
    notifyListeners();
  }

  bool hintBannerHidden = false;

  void keepPlayingAfterLimit() {
    final g = game;
    if (g == null) return;
    g.limitLifted = true;
    gameOver = false;
    _startTimer();
    _saveGame();
    notifyListeners();
  }

  // ----------------------------------------------------------------- winning
  void _win() {
    final g = game!;
    _stopTimer();
    g.solved = true;
    selected = -1;
    final ms = g.elapsedMs;
    final prev = bestTime(g.puzzle.difficulty);
    final newBest = prev == null || ms < prev;
    var earned = g.puzzle.difficulty.coins;
    if (prev != null && ms < prev) earned += (g.puzzle.difficulty.coins ~/ 2).clamp(5, 100);
    wallet.credit(earned, CoinTxType.puzzleReward);
    coinsInFlight += earned; // shown flying into the wallet on the Solved screen
    winsSinceAd++;
    final rec = records.where((r) => r.id == g.recordId).toList();
    final r = rec.isNotEmpty
        ? rec.first
        : (GameRecord(id: g.recordId, day: dayKey(DateTime.now()), level: g.puzzle.difficulty)..also(records.add));
    r
      ..won = true
      ..ms = ms
      ..hints = g.hintsUsed
      ..mistakes = g.mistakes
      ..daily = g.puzzle.dailyKey != null;
    _saveRecords();
    if (g.puzzle.dailyKey != null) {
      dailySolved.add(g.puzzle.dailyKey!);
      _prefs.setStringList('dailySolved', dailySolved.toList());
    }
    lastResult = SolveResult(
      difficulty: g.puzzle.difficulty,
      ms: ms,
      mistakes: g.mistakes,
      hints: g.hintsUsed,
      stars: g.stars,
      coins: earned,
      newBest: newBest,
      solution: g.puzzle.solution,
      daily: g.puzzle.dailyKey != null,
    );
    // Row-by-row completion wave, then the Solved screen.
    wave = {for (var i = 0; i < 81; i++) i: Board.row[i]};
    waveId++;
    celebrating = true;
    sfx.jingle();
    game = null;
    _celebratingGame = g;
    _saveGame();
    notifyListeners();
    Future.delayed(Duration(milliseconds: settings.reduceMotion ? 250 : 1700), () {
      celebrating = false;
      _celebratingGame = null;
      if (screen == AppScreen.game) replace(AppScreen.solved);
    });
  }

  GameState? _celebratingGame;

  /// The board shown on the gameplay screen (including the finishing wave).
  GameState? get boardGame => game ?? _celebratingGame;

  /// Leaving the Solved screen (Next Puzzle, Main Menu or Back): shows the
  /// full-page ad first when one is due, then continues. No coins are given.
  Future<void> leaveSolved(FutureOr<void> Function() go) async {
    if (_showingInterstitial) return;
    final ad = interstitial;
    if (ad != null && winsSinceAd >= AdConfig.interstitialEvery && ad.isReady) {
      _showingInterstitial = true;
      final coinsBefore = coins;
      try {
        adNotice = true; // "Advertisement" notice first (Families policy)
        notifyListeners();
        await Future<void>.delayed(adNoticeDelay);
        adNotice = false;
        notifyListeners();
        final shown = await ad.show();
        if (shown) winsSinceAd = 0;
      } finally {
        _showingInterstitial = false;
      }
      assert(coins == coinsBefore, 'a full-page ad must never change coins');
    }
    if (screen == AppScreen.solved) await go();
  }

  Future<void> nextPuzzle() async {
    final d = lastResult?.difficulty ?? Difficulty.easy;
    await startNewGame(d, replaceTop: false);
  }

  // ---------------------------------------------------------------- statistics
  int? bestTime(Difficulty d, {bool thisMonth = false}) {
    int? best;
    for (final r in _filtered(thisMonth)) {
      if (r.won && r.level == d && (best == null || r.ms < best)) best = r.ms;
    }
    return best;
  }

  Iterable<GameRecord> _filtered(bool thisMonth) {
    if (!thisMonth) return records;
    final now = DateTime.now();
    final prefix = '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}';
    return records.where((r) => r.day.startsWith(prefix));
  }

  int played({bool thisMonth = false}) => _filtered(thisMonth).length;
  int won({bool thisMonth = false}) => _filtered(thisMonth).where((r) => r.won).length;
  int noHintWins({bool thisMonth = false}) => _filtered(thisMonth).where((r) => r.won && r.hints == 0).length;

  int? averageTime({bool thisMonth = false}) {
    final w = _filtered(thisMonth).where((r) => r.won).toList();
    if (w.isEmpty) return null;
    return w.map((r) => r.ms).reduce((a, b) => a + b) ~/ w.length;
  }

  // --------------------------------------------------------- daily & streaks
  bool get todaySolved => dailySolved.contains(dayKey(DateTime.now()));

  /// Current streak of daily puzzles; one missed day per month is covered by a
  /// streak freeze. Today does not break the streak until it is over.
  int get currentStreak {
    var day = DateTime.now();
    if (!dailySolved.contains(dayKey(day))) day = day.subtract(const Duration(days: 1));
    return _streakEndingAt(day);
  }

  int _streakEndingAt(DateTime end) {
    var count = 0;
    final usedFreeze = <String>{};
    var day = DateTime(end.year, end.month, end.day);
    for (var guard = 0; guard < 4000; guard++) {
      final k = dayKey(day);
      if (dailySolved.contains(k)) {
        count++;
      } else {
        final month = k.substring(0, 7);
        final prev = day.subtract(const Duration(days: 1));
        if (count > 0 && !usedFreeze.contains(month) && dailySolved.contains(dayKey(prev))) {
          usedFreeze.add(month);
        } else {
          break;
        }
      }
      day = DateTime(day.year, day.month, day.day - 1);
    }
    return count;
  }

  /// True when the monthly streak freeze has protected a missed day this month.
  bool freezeUsedIn(int year, int month) {
    final first = DateTime(year, month, 1);
    final today = DateTime.now();
    for (var d = first; d.month == month && d.isBefore(today); d = DateTime(d.year, d.month, d.day + 1)) {
      final k = dayKey(d);
      if (dailySolved.contains(k)) continue;
      final prev = DateTime(d.year, d.month, d.day - 1);
      final next = DateTime(d.year, d.month, d.day + 1);
      if (dailySolved.contains(dayKey(prev)) && dailySolved.contains(dayKey(next))) return true;
    }
    return false;
  }

  int get bestStreak {
    var best = 0;
    for (final k in dailySolved) {
      final s = _streakEndingAt(parseDayKey(k));
      if (s > best) best = s;
    }
    return best;
  }

  int solvedInMonth(int year, int month) {
    final prefix = '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}';
    return dailySolved.where((k) => k.startsWith(prefix)).length;
  }

  // ------------------------------------------------------------------- resets
  void resetStatistics() {
    records = [];
    wallet.resetToZero();
    dailySolved = {};
    _prefs.remove('records');
    coinsInFlight = 0;
    _prefs.remove('dailySolved');
    notifyListeners();
  }

  void deleteSavedGame() {
    _stopTimer();
    game = null;
    _saveGame();
    notifyListeners();
  }
}

extension _Also<T> on T {
  T also(void Function(T) f) {
    f(this);
    return this;
  }
}

/// Makes [AppState] available to every widget.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);

  static AppState of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
