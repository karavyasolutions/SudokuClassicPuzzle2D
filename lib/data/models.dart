import '../engine/board.dart';
import '../engine/generator.dart';
import '../engine/hints.dart';

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime parseDayKey(String k) {
  final p = k.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

String formatTime(int ms) {
  final s = ms ~/ 1000;
  final h = s ~/ 3600;
  final m = (s % 3600) ~/ 60;
  final sec = s % 60;
  final mm = m.toString().padLeft(2, '0');
  final ss = sec.toString().padLeft(2, '0');
  return h > 0 ? '$h:$mm:$ss' : '$mm:$ss';
}

/// All player-adjustable options (PDF screen 10 + accessibility section).
class Settings {
  bool sound = true;
  bool music = true;
  bool haptics = true;
  bool highlightSame = true;
  bool showMistakes = true;
  bool autoRemoveNotes = false;
  bool darkTheme = false;
  int boardTheme = 0; // 0 Classic, 1 Warm paper, 2 Night, 3 Mint
  bool mistakeLimit = false;
  bool hideTimer = false;
  bool tapNumberFirst = false;
  int digitSize = 1; // 0 normal, 1 large, 2 extra large
  bool reduceMotion = false;
  bool leftHanded = false;
  bool boldDigits = false;

  Map<String, dynamic> toJson() => {
    'sound': sound,
    'music': music,
    'haptics': haptics,
    'highlightSame': highlightSame,
    'showMistakes': showMistakes,
    'autoRemoveNotes': autoRemoveNotes,
    'darkTheme': darkTheme,
    'boardTheme': boardTheme,
    'mistakeLimit': mistakeLimit,
    'hideTimer': hideTimer,
    'tapNumberFirst': tapNumberFirst,
    'digitSize': digitSize,
    'reduceMotion': reduceMotion,
    'leftHanded': leftHanded,
    'boldDigits': boldDigits,
  };

  static Settings fromJson(Map<String, dynamic> j) {
    final s = Settings();
    s.sound = j['sound'] as bool? ?? s.sound;
    s.music = j['music'] as bool? ?? s.music;
    s.haptics = j['haptics'] as bool? ?? s.haptics;
    s.highlightSame = j['highlightSame'] as bool? ?? s.highlightSame;
    s.showMistakes = j['showMistakes'] as bool? ?? s.showMistakes;
    s.autoRemoveNotes = j['autoRemoveNotes'] as bool? ?? s.autoRemoveNotes;
    s.darkTheme = j['darkTheme'] as bool? ?? s.darkTheme;
    s.boardTheme = j['boardTheme'] as int? ?? s.boardTheme;
    s.mistakeLimit = j['mistakeLimit'] as bool? ?? s.mistakeLimit;
    s.hideTimer = j['hideTimer'] as bool? ?? s.hideTimer;
    s.tapNumberFirst = j['tapNumberFirst'] as bool? ?? s.tapNumberFirst;
    s.digitSize = j['digitSize'] as int? ?? s.digitSize;
    s.reduceMotion = j['reduceMotion'] as bool? ?? s.reduceMotion;
    s.leftHanded = j['leftHanded'] as bool? ?? s.leftHanded;
    s.boldDigits = j['boldDigits'] as bool? ?? s.boldDigits;
    return s;
  }
}

class Snapshot {
  Snapshot(this.values, this.notes);
  final List<int> values;
  final List<int> notes;

  Map<String, dynamic> toJson() => {'v': values.join(), 'n': notes.join(',')};

  factory Snapshot.fromJson(Map<String, dynamic> j) => Snapshot(
    [for (final c in (j['v'] as String).split('')) int.parse(c)],
    [for (final c in (j['n'] as String).split(',')) int.parse(c)],
  );
}

/// The full, resumable state of one puzzle in progress.
class GameState {
  GameState(this.puzzle)
    : values = List<int>.of(puzzle.givens),
      notes = List<int>.filled(81, 0),
      recordId = DateTime.now().millisecondsSinceEpoch;

  final Puzzle puzzle;
  List<int> values;
  List<int> notes;
  int mistakes = 0;
  int hintsUsed = 0;
  int elapsedMs = 0;
  int entries = 0;
  bool limitLifted = false;
  bool solved = false;
  int recordId;
  List<Snapshot> undo = [];
  Hint? hint;
  int hintStage = 0; // 0 none, 1 area, 2 cell

  bool isGiven(int i) => puzzle.givens[i] != 0;
  bool isWrong(int i) => values[i] != 0 && values[i] != puzzle.solution[i];

  int placedCount(int d) => values.where((v) => v == d).length;

  int get filledByPlayer {
    var n = 0;
    for (var i = 0; i < 81; i++) {
      if (!isGiven(i) && values[i] != 0) n++;
    }
    return n;
  }

  bool get complete {
    for (var i = 0; i < 81; i++) {
      if (values[i] != puzzle.solution[i]) return false;
    }
    return true;
  }

  /// Cells whose digit clashes with the same digit in a row, column or box.
  Set<int> conflicts() {
    final out = <int>{};
    for (final u in Board.units) {
      for (var a = 0; a < 9; a++) {
        final ca = u[a];
        if (values[ca] == 0) continue;
        for (var b = a + 1; b < 9; b++) {
          final cb = u[b];
          if (values[cb] == values[ca]) {
            out.add(ca);
            out.add(cb);
          }
        }
      }
    }
    return out;
  }

  int get stars => StarRules.stars(level: puzzle.difficulty, ms: elapsedMs, mistakes: mistakes);

  Map<String, dynamic> toJson() => {
    'p': puzzle.toJson(),
    'v': values.join(),
    'n': notes.join(','),
    'm': mistakes,
    'h': hintsUsed,
    'e': elapsedMs,
    'en': entries,
    'll': limitLifted,
    's': solved,
    'r': recordId,
    'u': [for (final s in undo) s.toJson()],
    if (hint != null) 'hint': hint!.toJson(),
    'hs': hintStage,
  };

  static GameState fromJson(Map<String, dynamic> j) {
    final g = GameState(Puzzle.fromJson((j['p'] as Map).cast<String, dynamic>()));
    g.values = [for (final c in (j['v'] as String).split('')) int.parse(c)];
    g.notes = [for (final c in (j['n'] as String).split(',')) int.parse(c)];
    g.mistakes = j['m'] as int? ?? 0;
    g.hintsUsed = j['h'] as int? ?? 0;
    g.elapsedMs = j['e'] as int? ?? 0;
    g.entries = j['en'] as int? ?? 0;
    g.limitLifted = j['ll'] as bool? ?? false;
    g.solved = j['s'] as bool? ?? false;
    g.recordId = j['r'] as int? ?? g.recordId;
    g.undo = [for (final s in (j['u'] as List? ?? [])) Snapshot.fromJson((s as Map).cast<String, dynamic>())];
    if (j['hint'] != null) g.hint = Hint.fromJson((j['hint'] as Map).cast<String, dynamic>());
    g.hintStage = j['hs'] as int? ?? 0;
    return g;
  }
}

/// One played game, used for statistics (All time / This month).
class GameRecord {
  GameRecord({
    required this.id,
    required this.day,
    required this.level,
    this.won = false,
    this.ms = 0,
    this.hints = 0,
    this.mistakes = 0,
    this.daily = false,
  });

  final int id;
  final String day;
  final Difficulty level;
  bool won;
  int ms;
  int hints;
  int mistakes;
  bool daily;

  Map<String, dynamic> toJson() => {
    'i': id,
    'd': day,
    'l': level.name,
    'w': won,
    'ms': ms,
    'h': hints,
    'm': mistakes,
    'dy': daily,
  };

  factory GameRecord.fromJson(Map<String, dynamic> j) => GameRecord(
    id: j['i'] as int,
    day: j['d'] as String,
    level: Difficulty.byName(j['l'] as String),
    won: j['w'] as bool? ?? false,
    ms: j['ms'] as int? ?? 0,
    hints: j['h'] as int? ?? 0,
    mistakes: j['m'] as int? ?? 0,
    daily: j['dy'] as bool? ?? false,
  );
}

/// Result shown on the Puzzle Solved screen.
class SolveResult {
  SolveResult({
    required this.difficulty,
    required this.ms,
    required this.mistakes,
    required this.hints,
    required this.stars,
    required this.coins,
    required this.newBest,
    required this.solution,
    required this.daily,
  });

  final Difficulty difficulty;
  final int ms;
  final int mistakes;
  final int hints;
  final int stars;
  final int coins;
  final bool newBest;
  final List<int> solution;
  final bool daily;
}

/// Star rating: time AND mistakes. The player gets the LOWER of the two.
///
/// Mistakes (every wrong number typed counts; undo does not remove it):
///   0 - 5 mistakes  -> 3 stars
///   6 - 10 mistakes -> 2 stars
///   11+ mistakes    -> 1 star
///
/// Time (per level, minutes):      3 stars    2 stars    1 star
///   Beginner                      <= 5:00    <= 10:00   slower
///   Easy                          <= 8:00    <= 15:00   slower
///   Medium                        <= 12:00   <= 20:00   slower
///   Hard                          <= 18:00   <= 30:00   slower
///   Expert                        <= 25:00   <= 40:00   slower
///
/// Hints do not change the stars (they already cost coins).
class StarRules {
  static const threeMaxMistakes = 5, twoMaxMistakes = 10;

  /// [3-star limit, 2-star limit] in minutes for each level.
  static const Map<Difficulty, List<int>> timeMinutes = {
    Difficulty.beginner: [5, 10],
    Difficulty.easy: [8, 15],
    Difficulty.medium: [12, 20],
    Difficulty.hard: [18, 30],
    Difficulty.expert: [25, 40],
  };

  /// Time limit (ms) to still earn [stars] (3 or 2) on [level].
  static int timeLimitMs(Difficulty level, int stars) =>
      timeMinutes[level]![stars == 3 ? 0 : 1] * 60 * 1000;

  static int mistakeLimit(int stars) => stars == 3 ? threeMaxMistakes : twoMaxMistakes;

  static int timeStars(Difficulty level, int ms) {
    if (ms <= timeLimitMs(level, 3)) return 3;
    if (ms <= timeLimitMs(level, 2)) return 2;
    return 1;
  }

  static int mistakeStars(int mistakes) {
    if (mistakes <= threeMaxMistakes) return 3;
    if (mistakes <= twoMaxMistakes) return 2;
    return 1;
  }

  static int stars({required Difficulty level, required int ms, required int mistakes}) {
    final t = timeStars(level, ms), m = mistakeStars(mistakes);
    return t < m ? t : m;
  }

  /// Why the player got these stars, and what to do for one more next time.
  static String reason({required Difficulty level, required int ms, required int mistakes}) {
    final got = stars(level: level, ms: ms, mistakes: mistakes);
    if (got == 3) {
      return 'Perfect! Under ${formatTime(timeLimitMs(level, 3))} with at most $threeMaxMistakes mistakes.';
    }
    final want = got + 1;
    final needs = <String>[
      if (ms > timeLimitMs(level, want)) 'finish under ${formatTime(timeLimitMs(level, want))}',
      if (mistakes > mistakeLimit(want)) 'make at most ${mistakeLimit(want)} mistakes',
    ];
    return 'Next time for $want stars: ${needs.join(' and ')}.';
  }
}
