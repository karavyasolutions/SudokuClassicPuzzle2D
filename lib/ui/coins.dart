import 'dart:math';

import 'package:flutter/material.dart';

import '../ads/rewarded_ads.dart';
import '../data/app_state.dart';
import '../data/coin_wallet.dart';
import 'theme.dart';
import 'widgets.dart';

/// A shiny gold coin drawn in code.
class GoldCoin extends StatelessWidget {
  const GoldCoin({super.key, this.size = 24});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _CoinPainter()),
  );
}

class _CoinPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final r = s.width / 2;
    final c = Offset(r, r);
    canvas.drawCircle(c + Offset(0, r * 0.12), r * 0.96, Paint()..color = const Color(0xFFB9770E));
    canvas.drawCircle(
      c,
      r * 0.96,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFF0A8), Brand.gold, Color(0xFFF2A91B)],
        ).createShader(Offset.zero & s),
    );
    canvas.drawCircle(
      c,
      r * 0.70,
      Paint()
        ..color = const Color(0xFFE59A12)
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.12,
    );
    final star = Path();
    for (var k = 0; k < 10; k++) {
      final rad = k.isEven ? r * 0.42 : r * 0.18;
      final a = -pi / 2 + k * pi / 5;
      final p = c + Offset(rad * cos(a), rad * sin(a));
      k == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(star..close(), Paint()..color = const Color(0xFFFFF6CC));
    canvas.drawCircle(c + Offset(-r * 0.4, -r * 0.45), r * 0.14, Paint()..color = Colors.white.withValues(alpha: 0.8));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// The wallet chip. Flying coins land here; it bounces and counts up.
class CoinChip extends StatefulWidget {
  const CoinChip({super.key, this.onBlue = true, this.onTap});

  final bool onBlue;

  /// Optional tap action (the game screen opens the coin history).
  final VoidCallback? onTap;

  @override
  State<CoinChip> createState() => _CoinChipState();
}

class _CoinChipState extends State<CoinChip> {
  AppState? _app;

  Offset? _locate() {
    if (!mounted) return null;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset(box.size.height / 2 + 6, box.size.height / 2));
  }

  @override
  void dispose() {
    if (_app?.coinTargetLocator == _locate) _app!.coinTargetLocator = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    _app = app;
    app.coinTargetLocator = _locate;
    final ch = chromeOf(context);
    final bump = app.coinBumpId;
    return Semantics(
      label: '${app.coins} coins',
      button: widget.onTap != null,
      onTap: widget.onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: ExcludeSemantics(
        child: TweenAnimationBuilder<double>(
          key: ValueKey(bump),
          tween: Tween(begin: bump == 0 ? 1.0 : 1.28, end: 1.0),
          duration: const Duration(milliseconds: 380),
          curve: Curves.elasticOut,
          builder: (context, v, child) => Transform.scale(scale: v, child: child),
          child: Container(
            padding: const EdgeInsets.fromLTRB(6, 5, 14, 5),
            decoration: BoxDecoration(
              color: widget.onBlue ? Colors.white.withValues(alpha: 0.2) : ch.card,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: widget.onBlue ? Colors.white.withValues(alpha: 0.35) : ch.cardLip),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const GoldCoin(size: 26),
                const SizedBox(width: 6),
                Text('${app.coinsShown}', style: nunito(18, weight: 900, color: widget.onBlue ? Colors.white : ch.ink)),
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }
}

/// "Watch Ad +10" button. Asks first, then plays a rewarded ad.
class WatchAdButton extends StatelessWidget {
  const WatchAdButton({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final ads = app.ads;
    if (ads == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: ads,
      builder: (context, _) {
        final st = ads.status;
        final ready = st == AdStatus.ready;
        final label = switch (st) {
          AdStatus.ready => 'Watch Ad',
          AdStatus.loading => 'Loading ad',
          AdStatus.showing => 'Playing...',
          AdStatus.unavailable => 'No ad now',
        };
        return Semantics(
          button: true,
          label: ready ? 'Optional advertisement: watch an ad to earn ${AdConfig.rewardCoins} coins' : label,
          child: ExcludeSemantics(
            child: Opacity(
              opacity: ready ? 1 : 0.75,
              child: Tile3D(
                // Neutral colour, unlike the game's buttons: this is an ad offer.
                face: ready ? const Color(0xFF3B4256) : const Color(0xFF7D8CC4),
                depth: 4,
                radius: 22,
                padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
                onTap: () => _onTap(context, app),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (st == AdStatus.loading || st == AdStatus.showing)
                      const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                      )
                    else
                      Icon(ready ? Icons.smart_display_rounded : Icons.wifi_off_rounded, color: Colors.white, size: 22),
                    const SizedBox(width: 6),
                    if (ready) ...[const AdTag(), const SizedBox(width: 5)],
                    Text(label, style: nunito(15, weight: 900, color: Colors.white)),
                    if (ready) ...[
                      const SizedBox(width: 6),
                      Text('+${AdConfig.rewardCoins}', style: nunito(15, weight: 1000, color: const Color(0xFFFFF3B0))),
                      const SizedBox(width: 3),
                      const GoldCoin(size: 18),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _onTap(BuildContext context, AppState app) async {
    // Reward coins burst from the middle of the screen once the ad closes.
    const Offset? from = null;
    if (app.ads?.isReady != true) {
      await app.watchAd(from: from); // explains why and retries
      return;
    }
    app.sfx.tap();
    final ok = await confirmDialog(
      context,
      title: 'Watch an advertisement?',
      message: 'This is an optional ad. Watch the whole ad to get ${AdConfig.rewardCoins} coins.\nYou can say No and keep playing.',
      ok: 'Watch Ad',
      cancel: 'No thanks',
      okColor: Brand.green,
    );
    if (!ok) return;
    await app.watchAd(from: from);
  }
}

class _Flyer {
  _Flyer(this.from, this.burst, this.ctrl, this.startMs, this.share, this.spin);

  final Offset from, burst, ctrl;
  final double startMs;
  final int share;
  final double spin;
  bool landed = false;
}

/// Full-screen layer that animates coins bursting out and flying into the
/// wallet chip, with a sound and a chip bounce for every coin that lands.
class CoinFlightLayer extends StatefulWidget {
  const CoinFlightLayer({super.key});

  @override
  State<CoinFlightLayer> createState() => _CoinFlightLayerState();
}

class _CoinFlightLayerState extends State<CoinFlightLayer> with SingleTickerProviderStateMixin {
  static const _burstMs = 260.0, _flyMs = 560.0, _staggerMs = 70.0;
  late final AnimationController _c = AnimationController(vsync: this)..addListener(_tick);
  final _rng = Random();
  List<_Flyer> _flyers = [];
  Offset _target = Offset.zero;
  int _seen = 0;
  double _totalMs = 1;
  AppState? _app;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _start(AppState app) {
    // Finish any flight still running.
    for (final f in _flyers) {
      if (!f.landed) app.landCoins(f.share);
    }
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) {
      app.settleCoins();
      return;
    }
    final size = box.size;
    final t = app.coinTargetLocator?.call();
    _target = t != null ? box.globalToLocal(t) : Offset(size.width - 48, MediaQuery.paddingOf(context).top + 30);
    final from = app.coinFlyFrom != null ? box.globalToLocal(app.coinFlyFrom!) : size.center(Offset.zero);
    final amount = app.coinFlyAmount;
    final n = amount.clamp(1, 12);
    final base = amount ~/ n, extra = amount % n;
    final flyers = [
      for (var i = 0; i < n; i++)
        () {
          final a = _rng.nextDouble() * 2 * pi;
          final d = 40 + _rng.nextDouble() * 50;
          final burst = from + Offset(cos(a) * d, sin(a) * d * 0.8);
          final mid = Offset.lerp(burst, _target, 0.5)!;
          final ctrl = mid + Offset((_rng.nextDouble() - 0.5) * 160, -60 - _rng.nextDouble() * 80);
          return _Flyer(from, burst, ctrl, i * _staggerMs, base + (i < extra ? 1 : 0), 4 + _rng.nextDouble() * 4);
        }(),
    ];
    setState(() => _flyers = flyers);
    _totalMs = (n - 1) * _staggerMs + _burstMs + _flyMs + 40;
    _c.duration = Duration(milliseconds: _totalMs.round());
    app.sfx.whoosh();
    _c.forward(from: 0);
  }

  void _tick() {
    final app = _app;
    if (app == null) return;
    final now = _c.value * _totalMs;
    var landedNow = 0;
    for (final f in _flyers) {
      if (!f.landed && now >= f.startMs + _burstMs + _flyMs) {
        f.landed = true;
        landedNow += f.share;
      }
    }
    if (landedNow > 0) {
      app.sfx.coin();
      app.landCoins(landedNow);
    }
    if (_c.isCompleted) {
      final left = _flyers.where((f) => !f.landed).fold(0, (s, f) => s + f.share);
      for (final f in _flyers) {
        f.landed = true;
      }
      if (left > 0) app.landCoins(left);
      setState(() => _flyers = []);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    _app = app;
    if (app.coinFlyId != _seen) {
      _seen = app.coinFlyId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _start(app);
      });
    }
    if (_flyers.isEmpty) return const SizedBox.shrink();
    return IgnorePointer(
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final now = _c.value * _totalMs;
            const size = 30.0;
            return Stack(
              children: [
                for (final f in _flyers)
                  if (!f.landed && now >= f.startMs)
                    () {
                      final local = now - f.startMs;
                      Offset p;
                      double scale;
                      if (local < _burstMs) {
                        final k = Curves.easeOutBack.transform((local / _burstMs).clamp(0, 1));
                        p = Offset.lerp(f.from, f.burst, k)!;
                        scale = 0.3 + 0.9 * k;
                      } else {
                        final k = Curves.easeInCubic.transform(((local - _burstMs) / _flyMs).clamp(0, 1));
                        final a = Offset.lerp(f.burst, f.ctrl, k)!;
                        final b = Offset.lerp(f.ctrl, _target, k)!;
                        p = Offset.lerp(a, b, k)!;
                        scale = 1.2 - 0.5 * k;
                      }
                      final flip = cos(local / 1000 * f.spin * pi).abs().clamp(0.15, 1.0);
                      return Positioned(
                        left: p.dx - size / 2,
                        top: p.dy - size / 2,
                        child: Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.diagonal3Values(scale * flip, scale, 1),
                          child: const GoldCoin(size: size),
                        ),
                      );
                    }(),
              ],
            );
          },
        ),
      ),
    );
  }
}


enum _HintChoice { coins, video, no }

bool _hintPopupOpen = false;

/// Hint button: asks first ("Need a Hint?"), then either spends
/// [CoinRules.hintCost] coins or plays a rewarded video for a free hint.
/// Nothing is charged until the player picks "Yes".
Future<void> onHintTap(BuildContext context) async {
  final app = AppScope.of(context);
  if (_hintPopupOpen) return;
  if (app.hintInProgress) {
    app.hint(); // finishing a hint already paid for: free, no popup
    return;
  }
  if (!app.canHint) {
    if (app.game != null && !app.game!.solved && !app.paused) app.showToast('No hint available right now');
    return;
  }
  app.sfx.tap();
  _hintPopupOpen = true;
  final _HintChoice? choice;
  try {
    choice = await showDialog<_HintChoice>(
      context: context,
      barrierColor: Colors.black54,
      builder: (_) => const _HintDialog(),
    );
  } finally {
    _hintPopupOpen = false;
  }
  if (!context.mounted) return;
  switch (choice) {
    case _HintChoice.coins:
      if (app.hint() == HintResult.needCoins) await showNeedCoinsDialog(context);
    case _HintChoice.video:
      await app.watchAdForHint();
    case _HintChoice.no || null:
      break;
  }
}

class _HintDialog extends StatelessWidget {
  const _HintDialog();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final ch = chromeOf(context);
    final cost = CoinRules.hintCost;
    final afford = app.coins >= cost;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      child: Panel(
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              header: true,
              child: Text('Need a Hint?', textAlign: TextAlign.center, style: nunito(28, weight: 1000, color: Brand.header)),
            ),
            const SizedBox(height: 12),
            ExcludeSemantics(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Brand.sunny, Brand.orange],
                      ),
                      boxShadow: [
                        BoxShadow(color: Brand.orange.withValues(alpha: 0.45), blurRadius: 18, offset: const Offset(0, 6)),
                      ],
                    ),
                    child: const Icon(Icons.lightbulb_rounded, color: Colors.white, size: 56),
                  ),
                  Positioned(
                    right: -22,
                    bottom: -4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Brand.coral,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white, width: 2.5),
                      ),
                      child: Text('-$cost', style: nunito(20, weight: 1000, color: Colors.white)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: Brand.skyTop.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Brand.skyTop.withValues(alpha: 0.5), width: 2),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const GoldCoin(size: 22),
                  const SizedBox(width: 6),
                  Text('Coins ${app.coins}', style: nunito(18, weight: 900, color: Brand.header)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              afford ? 'Use $cost coins for a hint?' : 'You need $cost coins for a hint.\nOr watch an optional ad for a free hint.',
              textAlign: TextAlign.center,
              style: nunito(17, weight: 800, color: ch.ink),
            ),
            const SizedBox(height: 16),
            ChunkyButton(
              label: afford ? 'Yes, use $cost' : 'Not enough coins',
              icon: afford ? Icons.check_rounded : Icons.lock_rounded,
              color: Brand.green,
              height: 56,
              fontSize: 20,
              onTap: afford ? () => Navigator.pop(context, _HintChoice.coins) : null,
            ),
            const SizedBox(height: 12),
            _VideoHintButton(onTap: () => Navigator.pop(context, _HintChoice.video)),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const AdTag(),
                const SizedBox(width: 6),
                Text('Optional - plays an advertisement', style: nunito(13, weight: 700, color: ch.sub)),
              ],
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => Navigator.pop(context, _HintChoice.no),
              child: Text('No', style: nunito(19, weight: 900, color: ch.sub)),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Watch video instead": enabled only while a rewarded ad is ready.
class _VideoHintButton extends StatelessWidget {
  const _VideoHintButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ads = AppScope.of(context).ads;
    if (ads == null) {
      return const ChunkyButton(label: 'No ad right now', icon: Icons.wifi_off_rounded, color: Brand.orange, height: 52, fontSize: 18);
    }
    return ListenableBuilder(
      listenable: ads,
      builder: (context, _) {
        final ready = ads.isReady;
        final label = switch (ads.status) {
          AdStatus.ready => 'Watch Ad: free hint',
          AdStatus.loading || AdStatus.showing => 'Loading ad...',
          AdStatus.unavailable => 'No ad right now',
        };
        return ChunkyButton(
          label: label,
          icon: ready ? Icons.play_circle_fill_rounded : Icons.hourglass_top_rounded,
          color: Brand.orange,
          height: 52,
          fontSize: 18,
          onTap: ready ? onTap : null,
        );
      },
    );
  }
}

/// Small yellow "AD" marker: shows that a button plays an advertisement.
class AdTag extends StatelessWidget {
  const AdTag({super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
    decoration: BoxDecoration(color: const Color(0xFFFFE066), borderRadius: BorderRadius.circular(5)),
    child: Text('AD', style: nunito(11, weight: 1000, color: const Color(0xFF3A2E00), height: 1.2)),
  );
}

bool _needCoinsOpen = false;

/// Shown when a hint is tapped with fewer than [CoinRules.hintCost] coins.
/// Offers a rewarded ad; coins arrive only if the ad SDK confirms the reward.
Future<void> showNeedCoinsDialog(BuildContext context) async {
  if (_needCoinsOpen) return; // no stacked popups from rapid taps
  _needCoinsOpen = true;
  try {
    final app = AppScope.of(context);
    final watch = await confirmDialog(
      context,
      title: 'Not enough coins!',
      message: 'Watch an optional ad to earn ${AdConfig.rewardCoins} coins.\nA hint costs ${CoinRules.hintCost} coins - you have ${app.coins}.',
      ok: 'Watch Ad (+${AdConfig.rewardCoins} Coins)',
      okColor: Brand.green,
    );
    if (watch) await app.watchAd();
  } finally {
    _needCoinsOpen = false;
  }
}

/// Bottom sheet with the balance and every coin transaction, newest first.
Future<void> showCoinHistory(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) {
      final app = AppScope.of(ctx);
      final ch = chromeOf(ctx);
      final items = app.wallet.history;
      return ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.75),
        child: Container(
          decoration: BoxDecoration(
            color: ch.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          ),
          padding: EdgeInsets.fromLTRB(18, 14, 18, 14 + MediaQuery.paddingOf(ctx).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(color: ch.sub.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(3)),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  const GoldCoin(size: 34),
                  const SizedBox(width: 10),
                  Expanded(child: Text('${app.coins} coins', style: nunito(24, weight: 900, color: ch.ink))),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Each hint costs ${CoinRules.hintCost} coins. Watch an ad for +${AdConfig.rewardCoins}.',
                style: nunito(14, weight: 600, color: ch.sub),
              ),
              const SizedBox(height: 10),
              const Center(child: WatchAdButton()),
              const SizedBox(height: 12),
              Text('History', style: nunito(18, weight: 900, color: ch.ink)),
              const SizedBox(height: 6),
              if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Text('No transactions yet', textAlign: TextAlign.center, style: nunito(15, color: ch.sub)),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: items.length,
                    separatorBuilder: (_, _) => Divider(height: 1, color: ch.sub.withValues(alpha: 0.2)),
                    itemBuilder: (_, i) => _TxRow(tx: items[i]),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}

class _TxRow extends StatelessWidget {
  const _TxRow({required this.tx});

  final CoinTransaction tx;

  static String _two(int n) => n.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final ch = chromeOf(context);
    final t = tx.at.toLocal();
    final when = '${t.year}-${_two(t.month)}-${_two(t.day)} ${_two(t.hour)}:${_two(t.minute)}';
    final plus = tx.amount >= 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tx.type.label, style: nunito(16, weight: 800, color: ch.ink)),
                Text('$when  •  ${tx.balanceBefore} → ${tx.balanceAfter}', style: nunito(12.5, weight: 600, color: ch.sub)),
              ],
            ),
          ),
          Text(
            '${plus ? '+' : ''}${tx.amount}',
            style: nunito(18, weight: 900, color: plus ? Brand.green : const Color(0xFFE5484D)),
          ),
        ],
      ),
    );
  }
}

/// Shown for a moment before a full-page ad: tells the child that the next
/// screen is an advertisement, not part of the game.
class AdNoticeOverlay extends StatelessWidget {
  const AdNoticeOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    final ch = chromeOf(context);
    return ColoredBox(
      color: Colors.black.withValues(alpha: 0.6),
      child: Center(
        child: Semantics(
          liveRegion: true,
          label: 'Advertisement coming up. Close it to keep playing.',
          child: ExcludeSemantics(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 40),
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
              decoration: BoxDecoration(color: ch.card, borderRadius: BorderRadius.circular(22)),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const AdTag(),
                  const SizedBox(height: 10),
                  Text('Advertisement', style: nunito(24, weight: 1000, color: ch.ink)),
                  const SizedBox(height: 6),
                  Text(
                    'An ad is coming up.\nClose it to keep playing.',
                    textAlign: TextAlign.center,
                    style: nunito(16, weight: 700, color: ch.sub),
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
