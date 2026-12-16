import 'dart:math';

import 'package:flutter/material.dart';

import '../data/app_state.dart';
import 'theme.dart';

Chrome chromeOf(BuildContext context) => AppScope.of(context).settings.darkTheme ? Chrome.night : Chrome.light;

/// A chunky, tactile 3D tile: extruded bottom lip, soft drop shadow, glossy top,
/// and a springy press (sinks on touch, pops back with a gentle bounce).
class Tile3D extends StatefulWidget {
  const Tile3D({
    super.key,
    required this.face,
    this.lip,
    this.depth = 5,
    this.radius = 14,
    this.child,
    this.onTap,
    this.onLongPress,
    this.padding = EdgeInsets.zero,
    this.gloss = true,
    this.shadow = true,
    this.border,
    this.semanticLabel,
    this.selectedSemantics = false,
  });

  final Color face;
  final Color? lip;
  final double depth;
  final double radius;
  final Widget? child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final EdgeInsets padding;
  final bool gloss;
  final bool shadow;
  final BoxBorder? border;
  final String? semanticLabel;
  final bool selectedSemantics;

  @override
  State<Tile3D> createState() => _Tile3DState();
}

class _Tile3DState extends State<Tile3D> with SingleTickerProviderStateMixin {
  late final AnimationController _press = AnimationController.unbounded(vsync: this, value: 0);

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  void _down() {
    if (widget.onTap == null && widget.onLongPress == null) return;
    _press.animateTo(1, duration: const Duration(milliseconds: 60), curve: Curves.easeOut);
  }

  void _up() {
    _press.animateTo(0, duration: const Duration(milliseconds: 120), curve: Curves.easeOutBack);
  }

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(widget.radius);
    final lip = widget.lip ?? Brand.darker(widget.face, 0.18);
    final d = widget.depth;
    final interactive = widget.onTap != null || widget.onLongPress != null;
    final tile = AnimatedBuilder(
      animation: _press,
      builder: (context, child) {
        final p = _press.value;
        return Stack(
          fit: StackFit.passthrough,
          children: [
            Positioned.fill(
              top: d,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: lip,
                  borderRadius: r,
                  boxShadow: widget.shadow
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.18 * (1 - p * 0.6)),
                            blurRadius: 6 - p * 3,
                            offset: Offset(0, 3 - p * 2),
                          ),
                        ]
                      : null,
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.only(bottom: d),
              child: Transform.translate(offset: Offset(0, d * p), child: child),
            ),
          ],
        );
      },
      child: DecoratedBox(
        decoration: BoxDecoration(color: widget.face, borderRadius: r, border: widget.border),
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            if (widget.gloss)
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: r,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: const Alignment(0, 0.15),
                        colors: [Colors.white.withValues(alpha: 0.32), Colors.white.withValues(alpha: 0)],
                      ),
                    ),
                  ),
                ),
              ),
            Padding(padding: widget.padding, child: widget.child),
          ],
        ),
      ),
    );
    if (!interactive) {
      return Semantics(label: widget.semanticLabel, container: widget.semanticLabel != null, child: tile);
    }
    return Semantics(
      button: true,
      selected: widget.selectedSemantics,
      label: widget.semanticLabel,
      container: true,
      excludeSemantics: widget.semanticLabel != null,
      onTap: widget.onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _down(),
        onTapUp: (_) => _up(),
        onTapCancel: _up,
        onTap: widget.onTap,
        onLongPress: widget.onLongPress == null
            ? null
            : () {
                _up();
                widget.onLongPress!();
              },
        child: tile,
      ),
    );
  }
}

/// Wide chunky button used on menus and dialogs.
class ChunkyButton extends StatelessWidget {
  const ChunkyButton({
    super.key,
    required this.label,
    required this.color,
    this.onTap,
    this.sub,
    this.icon,
    this.height = 64,
    this.fontSize = 22,
    this.badge = false,
    this.textColor = Colors.white,
  });

  final String label;
  final String? sub;
  final IconData? icon;
  final Color color;
  final Color textColor;
  final VoidCallback? onTap;
  final double height;
  final double fontSize;
  final bool badge;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final face = enabled ? color : const Color(0xFFB9C0D4);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Tile3D(
          face: face,
          depth: 6,
          radius: height / 2.6,
          onTap: onTap == null
              ? null
              : () {
                  AppScope.of(context).sfx.press();
                  onTap!();
                },
          semanticLabel: sub == null ? label : '$label, $sub',
          child: SizedBox(
            height: height,
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[Icon(icon, color: textColor, size: fontSize + 4), const SizedBox(width: 10)],
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        label,
                        style: nunito(fontSize, weight: 900, color: textColor, spacing: 0.5).copyWith(
                          shadows: [Shadow(color: Brand.darker(face, 0.25), offset: const Offset(0, 2))],
                        ),
                      ),
                      if (sub != null)
                        Text(sub!, style: nunito(13, weight: 700, color: textColor.withValues(alpha: 0.92))),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        if (badge)
          Positioned(
            right: -2,
            top: -4,
            child: Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: Brand.mistake,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 3),
              ),
            ),
          ),
      ],
    );
  }
}

/// Round 3D icon button (pause, home, tools...).
class RoundButton extends StatelessWidget {
  const RoundButton({
    super.key,
    required this.icon,
    required this.label,
    this.onTap,
    this.size = 52,
    this.color,
    this.iconColor,
    this.active = false,
    this.badge,
    this.showLabel = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final double size;
  final Color? color;
  final Color? iconColor;
  final bool active;
  final String? badge;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final ch = chromeOf(context);
    final face = active ? Brand.sudokuBlue : (color ?? ch.card);
    final ic = active ? Colors.white : (iconColor ?? Brand.sudokuBlue);
    final btn = Stack(
      clipBehavior: Clip.none,
      children: [
        SizedBox(
          width: size,
          child: Tile3D(
            face: face,
            lip: active ? Brand.digitBlue : (color != null ? null : ch.cardLip),
            depth: 4,
            radius: size / 2,
            onTap: onTap == null
                ? null
                : () {
                    AppScope.of(context).sfx.tap();
                    onTap!();
                  },
            semanticLabel: badge == null ? label : '$label, $badge left',
            selectedSemantics: active,
            child: SizedBox(
              height: size,
              child: Icon(icon, color: ic, size: size * 0.5),
            ),
          ),
        ),
        if (badge != null)
          Positioned(
            right: -4,
            top: -4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: Brand.hint,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: Text(badge!, style: nunito(12, weight: 900, color: Colors.white)),
            ),
          ),
      ],
    );
    if (!showLabel) return btn;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        btn,
        const SizedBox(height: 4),
        ExcludeSemantics(
          child: Text(label, style: nunito(13, weight: 800, color: ch.sub)),
        ),
      ],
    );
  }
}

/// Soft gradient background with slowly floating translucent digits.
class AppBackground extends StatefulWidget {
  const AppBackground({super.key, required this.child, this.blue = false, this.digits = true});

  final Widget child;
  final bool blue;
  final bool digits;

  @override
  State<AppBackground> createState() => _AppBackgroundState();
}

class _AppBackgroundState extends State<AppBackground> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 30))..repeat();
  static final _rng = Random(7);
  static final _items = List.generate(
    14,
    (i) => (x: _rng.nextDouble(), y: _rng.nextDouble(), d: 1 + _rng.nextInt(9), s: 28 + _rng.nextDouble() * 60),
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final ch = chromeOf(context);
    final colors = widget.blue
        ? (ch.dark ? [const Color(0xFF2A3E9E), const Color(0xFF151F4A)] : [Brand.sudokuBlue, const Color(0xFF9DB2FF)])
        : [ch.bgTop, ch.bgBottom];
    final digitColor = widget.blue || ch.dark ? Colors.white : Brand.sudokuBlue;
    final animate = widget.digits && !app.settings.reduceMotion;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors),
      ),
      child: Stack(
        children: [
          if (widget.digits)
            Positioned.fill(
              child: ExcludeSemantics(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _c,
                    builder: (context, _) => LayoutBuilder(
                      builder: (context, box) {
                        return Stack(
                          children: [
                            for (final it in _items)
                              Positioned(
                                left: it.x * box.maxWidth - it.s / 3,
                                top: ((it.y - (animate ? _c.value : 0)) % 1.0) * (box.maxHeight + 120) - 80,
                                child: Text(
                                  '${it.d}',
                                  style: nunito(it.s, weight: 900, color: digitColor.withValues(alpha: 0.10)),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          Positioned.fill(child: widget.child),
        ],
      ),
    );
  }
}

/// Top bar with a Home button and a title (secondary screens).
class TitleBar extends StatelessWidget {
  const TitleBar({super.key, required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final ch = chromeOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          RoundButton(icon: Icons.home_rounded, label: 'Home', size: 48, onTap: app.goHome),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: nunito(28, weight: 900, color: ch.ink),
              ),
            ),
          ),
          SizedBox(width: 48, child: trailing),
        ],
      ),
    );
  }
}

/// Panel card with a soft 3D lip.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(16)});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final ch = chromeOf(context);
    return Tile3D(face: ch.card, lip: ch.cardLip, depth: 5, radius: 22, gloss: false, padding: padding, child: child);
  }
}

/// Stars row (filled count out of 3).
class StarsRow extends StatelessWidget {
  const StarsRow({super.key, required this.count, this.size = 48, this.visible = 3});

  final int count;
  final double size;
  final int visible;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$count of 3 stars',
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++)
              Padding(
                padding: EdgeInsets.only(bottom: i == 1 ? size * 0.25 : 0, left: 4, right: 4),
                child: AnimatedScale(
                  scale: i < visible ? 1 : 0,
                  duration: const Duration(milliseconds: 320),
                  curve: Curves.elasticOut,
                  child: Icon(
                    Icons.star_rounded,
                    size: i == 1 ? size * 1.2 : size,
                    color: i < count ? Brand.gold : Colors.black.withValues(alpha: 0.12),
                    shadows: i < count ? [const Shadow(color: Color(0xFFC98A00), offset: Offset(0, 3))] : null,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Celebration confetti in the blue / mint / gold palette.
class Confetti extends StatefulWidget {
  const Confetti({super.key});

  @override
  State<Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<Confetti> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))
    ..forward();
  final _rng = Random();
  late final _parts = List.generate(
    90,
    (i) => (
      x: _rng.nextDouble(),
      vx: (_rng.nextDouble() - 0.5) * 0.5,
      vy: 0.6 + _rng.nextDouble() * 0.9,
      rot: _rng.nextDouble() * pi,
      spin: (_rng.nextDouble() - 0.5) * 12,
      color: const [Brand.sudokuBlue, Brand.success, Brand.gold, Brand.hint, Color(0xFF9B7BFF)][i % 5],
      w: 6 + _rng.nextDouble() * 6,
    ),
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(painter: _ConfettiPainter(_parts, _c.value), size: Size.infinite),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.parts, this.t);

  final List<({double x, double vx, double vy, double rot, double spin, Color color, double w})> parts;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in parts) {
      final x = (p.x + p.vx * t) * size.width;
      final y = -20 + (p.vy * t + 0.5 * t * t) * size.height;
      final paint = Paint()..color = p.color.withValues(alpha: (1.4 - t).clamp(0, 1));
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.rot + p.spin * t);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: p.w, height: p.w * 0.55),
          const Radius.circular(2),
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter old) => old.t != t;
}

/// Gentle confirm dialog in the game's style.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String ok,
  String cancel = 'Cancel',
  Color? okColor,
}) async {
  final ch = chromeOf(context);
  final r = await showDialog<bool>(
    context: context,
    barrierColor: Colors.black54,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      child: Panel(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: nunito(24, weight: 900, color: ch.ink),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: nunito(16, weight: 600, color: ch.sub),
            ),
            const SizedBox(height: 20),
            ChunkyButton(
              label: ok,
              color: okColor ?? Brand.sudokuBlue,
              height: 54,
              onTap: () => Navigator.pop(ctx, true),
            ),
            const SizedBox(height: 12),
            ChunkyButton(
              label: cancel,
              color: const Color(0xFF8E97C2),
              height: 48,
              fontSize: 18,
              onTap: () => Navigator.pop(ctx, false),
            ),
          ],
        ),
      ),
    ),
  );
  return r ?? false;
}
