import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../data/app_state.dart';
import '../ui/widgets.dart';
import 'rewarded_ads.dart';

/// Shows [child] with one banner ad under it. A single banner is shared by all
/// screens, so changing screen does not request a new ad. Until an ad has
/// loaded - or with no internet - [child] fills the whole space.
/// When the banner shows, it takes over the bottom system-bar inset.
///
/// Google Play Families policy: the ad must never look like the game. It sits
/// on a plain grey strip (not the game's blue), is labelled "Advertisement",
/// and is kept apart from the game buttons by a gap.
class BannerFrame extends StatefulWidget {
  const BannerFrame({super.key, required this.show, required this.child});

  /// False on the launch splash: no ads while the app is starting.
  final bool show;
  final Widget child;

  /// Stands in for a loaded ad in layout tests (no ad SDK there).
  @visibleForTesting
  static Widget? fakeAd;

  @override
  State<BannerFrame> createState() => _BannerFrameState();
}

class _BannerFrameState extends State<BannerFrame> {
  static const _size = AdSize.banner;
  static const _backoff = [15, 30, 60, 120];

  BannerAd? _ad;
  bool _loaded = false;
  bool _started = false;
  Timer? _retry;
  int _failures = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _startIfNeeded();
  }

  @override
  void didUpdateWidget(BannerFrame old) {
    super.didUpdateWidget(old);
    _startIfNeeded();
  }

  void _startIfNeeded() {
    if (_started || !widget.show || !AppScope.of(context).bannerAds) return;
    _started = true;
    _load();
  }

  void _retryLater() {
    if (!mounted) return;
    final wait = _backoff[_failures.clamp(0, _backoff.length - 1)];
    _failures++;
    _retry?.cancel();
    _retry = Timer(Duration(seconds: wait), _load);
  }

  Future<void> _load() async {
    try {
      await initMobileAds();
    } catch (_) {
      _retryLater();
      return;
    }
    if (!mounted) return;
    final ad = BannerAd(
      adUnitId: AdConfig.bannerUnitId,
      size: _size,
      request: const AdRequest(nonPersonalizedAds: true),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          _failures = 0;
          if (mounted) setState(() => _loaded = true);
        },
        onAdFailedToLoad: (ad, error) {
          logAdError('banner', error);
          // A failed refresh keeps the banner that is already on screen.
          if (_loaded) return;
          ad.dispose();
          _ad = null;
          _retryLater();
        },
      ),
    );
    _ad = ad;
    try {
      await ad.load();
    } catch (_) {
      ad.dispose();
      _ad = null;
      _retryLater();
    }
  }

  @override
  void dispose() {
    _retry?.cancel();
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    final content = BannerFrame.fakeAd ?? (ad != null && _loaded ? AdWidget(ad: ad) : null);
    final visible = widget.show && content != null;
    final media = MediaQuery.of(context);
    final bottom = media.padding.bottom;
    final dark = chromeOf(context).dark;
    return Column(
      children: [
        Expanded(
          child: MediaQuery(data: media.removePadding(removeBottom: visible), child: widget.child),
        ),
        if (visible)
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: dark ? const Color(0xFF1B1F2A) : const Color(0xFFECEEF2),
            border: Border(top: BorderSide(color: dark ? const Color(0xFF3A4052) : const Color(0xFFC9CED8), width: 1)),
          ),
          padding: EdgeInsets.only(top: 10, bottom: bottom + 6),
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Advertisement',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                  color: dark ? const Color(0xFFA0A6B5) : const Color(0xFF6B7280),
                ),
              ),
              const SizedBox(height: 4),
              SizedBox(
                width: _size.width.toDouble(),
                height: _size.height.toDouble(),
                child: content,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
