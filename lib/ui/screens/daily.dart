import 'package:flutter/material.dart';

import '../../data/app_state.dart';
import '../../data/models.dart';
import '../theme.dart';
import '../widgets.dart';

/// Screen 8: a fresh puzzle each day, calendar, streak and month trophy.
class DailyScreen extends StatefulWidget {
  const DailyScreen({super.key});

  @override
  State<DailyScreen> createState() => _DailyScreenState();
}

class _DailyScreenState extends State<DailyScreen> with SingleTickerProviderStateMixin {
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  late final AnimationController _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
    ..forward();

  static const _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  bool get _canNext {
    final now = DateTime.now();
    return _month.isBefore(DateTime(now.year, now.month));
  }

  bool get _canPrev {
    final now = DateTime.now();
    return _month.isAfter(DateTime(now.year - 1, now.month));
  }

  void _shift(int delta) {
    if (delta > 0 && !_canNext || delta < 0 && !_canPrev) return;
    setState(() => _month = DateTime(_month.year, _month.month + delta));
    _pop.forward(from: 0);
  }

  Future<void> _play(AppState app, DateTime day) async {
    final key = dayKey(day);
    if (app.dailySolved.contains(key)) {
      app.showToast('Already solved - great job!');
      return;
    }
    final g = app.game;
    if (app.hasSavedGame && g!.puzzle.dailyKey != key) {
      final ok = await confirmDialog(
        context,
        title: 'Start this daily puzzle?',
        message: 'Your game in progress will be replaced.',
        ok: 'PLAY',
        okColor: Brand.hint,
      );
      if (!ok) return;
    }
    await app.startDaily(day);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final ch = chromeOf(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final first = DateTime(_month.year, _month.month, 1);
    final daysIn = DateTime(_month.year, _month.month + 1, 0).day;
    final lead = first.weekday - 1;
    final solvedThisMonth = app.solvedInMonth(_month.year, _month.month);
    final todayDiff = AppState.dailyDifficulty(today);
    final streak = app.currentStreak;
    final freezeUsed = app.freezeUsedIn(now.year, now.month);

    return AppBackground(
      digits: false,
      child: SafeArea(
        child: Column(
          children: [
            const TitleBar(title: 'DAILY'),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 20),
                child: Column(
                  children: [
                    GestureDetector(
                      onHorizontalDragEnd: (d) {
                        final v = d.primaryVelocity ?? 0;
                        if (v < -200) _shift(1);
                        if (v > 200) _shift(-1);
                      },
                      child: Panel(
                        child: Column(
                          children: [
                            Row(
                              children: [
                                IconButton(
                                  tooltip: 'Previous month',
                                  onPressed: _canPrev ? () => _shift(-1) : null,
                                  icon: Icon(Icons.chevron_left_rounded, size: 32, color: ch.ink),
                                ),
                                Expanded(
                                  child: Text(
                                    '${_months[_month.month - 1]} ${_month.year}',
                                    textAlign: TextAlign.center,
                                    style: nunito(20, weight: 900, color: ch.ink),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Next month',
                                  onPressed: _canNext ? () => _shift(1) : null,
                                  icon: Icon(Icons.chevron_right_rounded, size: 32, color: ch.ink),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                for (final w in ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
                                  Expanded(
                                    child: ExcludeSemantics(
                                      child: Text(
                                        w,
                                        textAlign: TextAlign.center,
                                        style: nunito(13, weight: 900, color: ch.sub),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            AnimatedBuilder(
                              animation: _pop,
                              builder: (context, _) => GridView.count(
                                crossAxisCount: 7,
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                mainAxisSpacing: 6,
                                crossAxisSpacing: 4,
                                children: [
                                  for (var i = 0; i < lead; i++) const SizedBox(),
                                  for (var d = 1; d <= daysIn; d++)
                                    _dayCell(app, ch, DateTime(_month.year, _month.month, d), today, d),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: Panel(
                            child: Semantics(
                              label: 'Streak $streak days',
                              child: ExcludeSemantics(
                                child: Row(
                                  children: [
                                    const Icon(Icons.local_fire_department_rounded, color: Brand.hint, size: 34),
                                    const SizedBox(width: 6),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('Streak', style: nunito(13, weight: 800, color: ch.sub)),
                                        Text(
                                          '$streak day${streak == 1 ? '' : 's'}',
                                          style: nunito(20, weight: 900, color: ch.ink),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Panel(
                            child: Semantics(
                              label: freezeUsed ? 'Streak freeze used this month' : 'Streak freeze ready',
                              child: ExcludeSemantics(
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.ac_unit_rounded,
                                      color: freezeUsed ? ch.sub : const Color(0xFF3FB8E8),
                                      size: 30,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text('Streak freeze', style: nunito(13, weight: 800, color: ch.sub)),
                                          Text(
                                            freezeUsed ? 'Used' : '1 ready',
                                            style: nunito(18, weight: 900, color: ch.ink),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    ChunkyButton(
                      label: app.todaySolved ? 'SOLVED TODAY' : 'PLAY TODAY',
                      sub: app.todaySolved ? 'Come back tomorrow!' : '${todayDiff.label} puzzle',
                      icon: app.todaySolved ? Icons.check_circle_rounded : Icons.play_arrow_rounded,
                      color: app.todaySolved ? Brand.success : Brand.sudokuBlue,
                      height: 68,
                      onTap: () => _play(app, today),
                    ),
                    const SizedBox(height: 18),
                    Panel(
                      child: Row(
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 400),
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              boxShadow: solvedThisMonth >= 15
                                  ? [
                                      BoxShadow(
                                        color: Brand.gold.withValues(alpha: 0.8),
                                        blurRadius: 18,
                                        spreadRadius: 2,
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Icon(
                              Icons.emoji_events_rounded,
                              size: 40,
                              color: solvedThisMonth >= 20 ? Brand.gold : ch.sub.withValues(alpha: 0.5),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Semantics(
                              label: 'Month badge: $solvedThisMonth of 20 days solved',
                              child: ExcludeSemantics(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      solvedThisMonth >= 20 ? 'Trophy earned!' : 'Month badge',
                                      style: nunito(17, weight: 900, color: ch.ink),
                                    ),
                                    Text(
                                      'Solve 20 days to earn the trophy ($solvedThisMonth/20)',
                                      style: nunito(13, weight: 700, color: ch.sub),
                                    ),
                                    const SizedBox(height: 6),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: LinearProgressIndicator(
                                        value: (solvedThisMonth / 20).clamp(0, 1),
                                        minHeight: 10,
                                        color: Brand.gold,
                                        backgroundColor: ch.sub.withValues(alpha: 0.15),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dayCell(AppState app, Chrome ch, DateTime day, DateTime today, int d) {
    final key = dayKey(day);
    final solved = app.dailySolved.contains(key);
    final isToday = day == today;
    final future = day.isAfter(today);
    final missed = !solved && !future && !isToday;
    final t = app.settings.reduceMotion ? 1.0 : ((_pop.value - d * 0.015) / 0.4).clamp(0.0, 1.0);

    Color? bg;
    Color fg = ch.sub.withValues(alpha: future ? 0.45 : 1);
    if (solved) {
      bg = Brand.success;
      fg = Colors.white;
    } else if (isToday) {
      bg = Brand.sudokuBlue;
      fg = Colors.white;
    }
    final label =
        '$d ${_months[day.month - 1]}, '
        '${solved
            ? 'solved'
            : isToday
            ? 'today'
            : future
            ? 'not yet available'
            : 'missed, tap to replay'}';
    return Semantics(
      button: !future,
      label: label,
      child: ExcludeSemantics(
        child: GestureDetector(
          onTap: future ? null : () => _play(app, day),
          child: Transform.scale(
            scale: solved ? Curves.elasticOut.transform(t) : 1,
            child: Container(
              decoration: BoxDecoration(
                color: bg,
                shape: BoxShape.circle,
                border: missed
                    ? Border.all(color: ch.sub.withValues(alpha: 0.4), width: 1.5)
                    : (isToday && solved ? Border.all(color: Brand.sudokuBlue, width: 3) : null),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Text('$d', style: nunito(15, weight: 900, color: fg)),
                  if (missed)
                    Positioned(right: 0, bottom: 0, child: Icon(Icons.replay_rounded, size: 12, color: ch.sub)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
