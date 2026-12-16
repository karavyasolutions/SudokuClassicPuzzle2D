import 'dart:math';

import 'package:flutter/material.dart';

import '../data/app_state.dart';
import '../data/models.dart';
import '../engine/board.dart';
import 'theme.dart';
import 'widgets.dart';

/// The interactive 9 x 9 board: 3D tiles on a dark plate whose gaps form bold
/// 3 x 3 box borders, with layered highlights and springy animations.
class SudokuBoard extends StatefulWidget {
  const SudokuBoard({super.key, required this.game, this.hidden = false});

  final GameState game;
  final bool hidden;

  @override
  State<SudokuBoard> createState() => _SudokuBoardState();
}

class _SudokuBoardState extends State<SudokuBoard> with TickerProviderStateMixin {
  late final _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 120), value: 1);
  late final _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 320), value: 1);
  late final _wave = AnimationController(vsync: this, duration: const Duration(milliseconds: 900), value: 1);
  late final _tilt = AnimationController(vsync: this, duration: const Duration(milliseconds: 260));
  late final _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat(reverse: true);
  late final _flip = AnimationController(vsync: this, duration: const Duration(milliseconds: 300));
  int _seenPop = -1, _seenShake = -1, _seenWave = -1;
  Offset _tiltTarget = Offset.zero;
  Offset _tiltFrom = Offset.zero;

  @override
  void initState() {
    super.initState();
    _flip.value = widget.hidden ? 1 : 0;
  }

  @override
  void didUpdateWidget(covariant SudokuBoard old) {
    super.didUpdateWidget(old);
    if (old.hidden != widget.hidden) {
      widget.hidden ? _flip.forward() : _flip.reverse();
    }
  }

  @override
  void dispose() {
    for (final c in [_pop, _shake, _wave, _tilt, _pulse, _flip]) {
      c.dispose();
    }
    super.dispose();
  }

  void _syncEvents(AppState app) {
    final reduce = app.settings.reduceMotion;
    if (app.popId != _seenPop) {
      _seenPop = app.popId;
      if (!reduce) _pop.forward(from: 0);
    }
    if (app.shakeId != _seenShake) {
      _seenShake = app.shakeId;
      if (!reduce) _shake.forward(from: 0);
    }
    if (app.waveId != _seenWave) {
      _seenWave = app.waveId;
      if (!reduce && app.wave.isNotEmpty) {
        final maxOrder = app.wave.values.fold<int>(0, max);
        _wave.duration = Duration(milliseconds: 420 + maxOrder * 55);
        _wave.forward(from: 0);
      }
    }
  }

  Offset get _tiltValue {
    final t = Curves.easeOut.transform(_tilt.value);
    return Offset.lerp(_tiltFrom, _tiltTarget, t)!;
  }

  void _setTilt(Offset target) {
    _tiltFrom = _tiltValue;
    _tiltTarget = target;
    _tilt.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    _syncEvents(app);
    final reduce = app.settings.reduceMotion;
    return LayoutBuilder(
      builder: (context, box) {
        final size = min(box.maxWidth, box.maxHeight);
        final board = AnimatedBuilder(
          animation: Listenable.merge([_pop, _shake, _wave, _pulse, _flip]),
          builder: (context, _) => _buildBoard(app, size),
        );
        if (reduce) return SizedBox(width: size, height: size, child: board);
        return Listener(
          onPointerDown: (e) => _setTilt(_tiltFor(e.localPosition, size)),
          onPointerMove: (e) {
            _tiltFrom = _tiltFor(e.localPosition, size);
            _tiltTarget = _tiltFrom;
            _tilt.value = 1;
          },
          onPointerUp: (_) => _setTilt(Offset.zero),
          onPointerCancel: (_) => _setTilt(Offset.zero),
          child: AnimatedBuilder(
            animation: _tilt,
            builder: (context, child) {
              final t = _tiltValue;
              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.0011)
                  ..rotateX(t.dy)
                  ..rotateY(t.dx),
                child: child,
              );
            },
            child: SizedBox(width: size, height: size, child: board),
          ),
        );
      },
    );
  }

  Offset _tiltFor(Offset p, double size) {
    const maxA = 0.05; // ~3 degrees
    final dx = ((p.dx / size) - 0.5).clamp(-0.5, 0.5) * 2;
    final dy = ((p.dy / size) - 0.5).clamp(-0.5, 0.5) * 2;
    return Offset(dx * maxA, -dy * maxA);
  }

  Widget _buildBoard(AppState app, double size) {
    final g = widget.game;
    final s = app.settings;
    final colors = BoardColors.all[s.boardTheme.clamp(0, 3)];
    const pad = 3.5, boxGap = 3.5, cellGap = 1.2, plateDepth = 5.0;
    final inner = size - plateDepth;
    final cell = (inner - 2 * pad - 2 * boxGap - 6 * cellGap) / 9;
    double pos(int k) => pad + k * (cell + cellGap) + (k ~/ 3) * (boxGap - cellGap);

    final conflicts = g.conflicts();
    final hint = g.hint;
    final hintStage = hint == null ? 0 : g.hintStage;
    final areaCells = hintStage >= 1 ? hint!.areaCells.toSet() : const <int>{};
    final sel = app.selected;
    final selVal = sel >= 0 ? g.values[sel] : 0;
    final hl = app.peekDigit != 0
        ? app.peekDigit
        : (s.tapNumberFirst && app.activeDigit != 0 ? app.activeDigit : selVal);

    final children = <Widget>[];
    // Box backgrounds (gap colour) on the dark plate -> bold 3 x 3 borders.
    for (var b = 0; b < 9; b++) {
      final x = pos((b % 3) * 3) - cellGap;
      final y = pos((b ~/ 3) * 3) - cellGap;
      final w = 3 * cell + 4 * cellGap;
      children.add(
        Positioned(
          left: x,
          top: y,
          width: w,
          height: w,
          child: DecoratedBox(
            decoration: BoxDecoration(color: colors.gap, borderRadius: BorderRadius.circular(3)),
          ),
        ),
      );
    }

    final flip = _flip.value;
    for (var i = 0; i < 81; i++) {
      final r = Board.row[i], c = Board.col[i];
      final v = g.values[i];
      final given = g.isGiven(i);
      final wrong = s.showMistakes && g.isWrong(i);
      final conflict = conflicts.contains(i);
      final isSel = i == sel;

      Color face = colors.cell;
      if (!widget.hidden) {
        if (sel >= 0 && (Board.row[sel] == r || Board.col[sel] == c || Board.box[sel] == Board.box[i])) {
          face = colors.region;
        }
        if (s.highlightSame && hl != 0 && v == hl) face = colors.same;
        if (areaCells.contains(i)) face = colors.hintArea;
        if (hintStage == 2 && hint!.cell == i) {
          face = Color.lerp(colors.hintCell, colors.hintArea, _pulse.value * 0.6)!;
        }
        if (isSel) face = colors.selected;
        if ((wrong || conflict) && v != 0 && !given) face = colors.mistakeBg;
        if (conflict && given) face = Color.lerp(face, colors.mistakeBg, 0.6)!;
      }

      // Wave intensity (row/column/box completion or final win wave).
      double wave = 0;
      if (_wave.value < 1 && app.wave.containsKey(i)) {
        final total = _wave.duration!.inMilliseconds.toDouble();
        final tMs = _wave.value * total - app.wave[i]! * 55;
        if (tMs > 0 && tMs < 380) wave = sin(pi * tMs / 380);
      }
      if (wave > 0) face = Color.lerp(face, Brand.success.withValues(alpha: 1), wave * 0.45)!;

      double scale = 1 + wave * 0.1;
      if (i == app.popCell && _pop.value < 1) scale *= 1.2 - 0.2 * Curves.easeOut.transform(_pop.value);
      double dx = 0;
      if (i == app.shakeCell && _shake.value < 1) dx = sin(_shake.value * pi * 6) * 4 * (1 - _shake.value);

      // Pause privacy flip: tiles turn over to neutral '?' tiles.
      final flipAngle = flip * pi;
      final showBack = flip > 0.5;

      Widget content;
      if (showBack) {
        content = Center(
          child: Text('?', style: nunito(cell * 0.5, weight: 900, color: colors.notes.withValues(alpha: 0.5))),
        );
      } else if (v != 0) {
        final factor = const [0.92, 1.0, 1.12][s.digitSize.clamp(0, 2)];
        final fs = min(cell * 0.82, max(24.0, cell * 0.66) * factor);
        final ink = given ? colors.given : ((wrong || conflict) ? colors.mistakeInk : colors.player);
        content = Stack(
          children: [
            Center(
              child: Text(
                '$v',
                style: nunito(fs, weight: given ? 900 : (s.boldDigits ? 900 : 700), color: ink, height: 1.0),
              ),
            ),
            if ((wrong || conflict) && !given)
              Positioned(
                right: 1,
                top: 1,
                child: Icon(Icons.close_rounded, size: max(10, cell * 0.3), color: colors.mistakeInk),
              ),
          ],
        );
      } else if (g.notes[i] != 0) {
        content = Padding(
          padding: const EdgeInsets.all(1.5),
          child: GridView.count(
            crossAxisCount: 3,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            children: [
              for (var d = 1; d <= 9; d++)
                Center(
                  child: Text(
                    g.notes[i] & Board.bit(d) != 0 ? '$d' : '',
                    style: nunito(
                      cell * 0.27,
                      weight: d == hl ? 900 : 700,
                      color: d == hl ? colors.player : colors.notes,
                      height: 1.0,
                    ),
                  ),
                ),
            ],
          ),
        );
      } else {
        content = const SizedBox.shrink();
      }

      final label = StringBuffer('Row ${r + 1}, column ${c + 1}, ');
      if (widget.hidden) {
        label.write('hidden');
      } else if (v != 0) {
        label.write('$v, ${given ? 'given' : 'your number'}');
        if (wrong || conflict) label.write(', mistake');
      } else {
        label.write('empty');
        if (g.notes[i] != 0) label.write(', notes ${Board.digits(g.notes[i]).join(' ')}');
      }
      if (isSel) label.write(', selected');

      final faceColor = showBack ? colors.cell : face;
      children.add(
        Positioned(
          left: pos(c) + dx,
          top: pos(r),
          width: cell,
          height: cell,
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.002)
              ..rotateY(flipAngle > pi / 2 ? flipAngle - pi : flipAngle)
              ..scaleByDouble(scale, scale, 1, 1),
            child: Tile3D(
              key: ValueKey('cell$i'),
              face: faceColor,
              lip: Color.lerp(colors.lip, faceColor, 0.2),
              depth: 1.5,
              radius: 3,
              shadow: false,
              border: isSel && !widget.hidden ? Border.all(color: colors.player, width: 2) : null,
              onTap: widget.hidden ? null : () => app.tapCell(i),
              semanticLabel: label.toString(),
              selectedSemantics: isSel,
              child: content,
            ),
          ),
        ),
      );
    }

    return Tile3D(
      face: colors.plate,
      lip: Brand.darker(colors.plate, 0.08),
      depth: plateDepth,
      radius: 12,
      gloss: false,
      child: SizedBox(
        width: size,
        height: inner,
        child: Stack(children: children),
      ),
    );
  }
}

/// Lightweight read-only board for previews (menu, How To Play, solved card).
class MiniBoard extends StatelessWidget {
  const MiniBoard({
    super.key,
    required this.values,
    this.givens,
    this.highlight = const {},
    this.highlightColor,
    this.colors = BoardColors.classic,
    this.fontScale = 1,
  });

  final List<int> values;
  final List<int>? givens;
  final Map<int, Color> highlight;
  final Color? highlightColor;
  final BoardColors colors;
  final double fontScale;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: CustomPaint(painter: _MiniPainter(values, givens, highlight, colors, fontScale)),
    );
  }
}

class _MiniPainter extends CustomPainter {
  _MiniPainter(this.values, this.givens, this.highlight, this.colors, this.fontScale);

  final List<int> values;
  final List<int>? givens;
  final Map<int, Color> highlight;
  final BoardColors colors;
  final double fontScale;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final plate = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(s * 0.04));
    canvas.drawRRect(plate.shift(Offset(0, s * 0.015)), Paint()..color = Brand.darker(colors.plate, 0.08));
    canvas.drawRRect(plate, Paint()..color = colors.plate);
    final pad = s * 0.012, boxGap = s * 0.012, gap = s * 0.004;
    final cell = (s - 2 * pad - 2 * boxGap - 6 * gap) / 9;
    double pos(int k) => pad + k * (cell + gap) + (k ~/ 3) * (boxGap - gap);
    for (var b = 0; b < 9; b++) {
      final x = pos((b % 3) * 3) - gap, y = pos((b ~/ 3) * 3) - gap;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, 3 * cell + 4 * gap, 3 * cell + 4 * gap),
          Radius.circular(s * 0.006),
        ),
        Paint()..color = colors.gap,
      );
    }
    for (var i = 0; i < 81; i++) {
      final rect = Rect.fromLTWH(pos(i % 9), pos(i ~/ 9), cell, cell);
      final face = highlight[i] ?? colors.cell;
      final rr = RRect.fromRectAndRadius(rect, Radius.circular(cell * 0.08));
      canvas.drawRRect(rr.shift(Offset(0, cell * 0.04)), Paint()..color = colors.lip);
      canvas.drawRRect(rr, Paint()..color = face);
      final v = values[i];
      if (v == 0) continue;
      final given = givens == null || givens![i] != 0;
      final tp = TextPainter(
        text: TextSpan(
          text: '$v',
          style: nunito(
            cell * 0.66 * fontScale,
            weight: given ? 900 : 700,
            color: given ? colors.given : colors.player,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, rect.center - Offset(tp.width / 2, tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _MiniPainter old) => true;
}
