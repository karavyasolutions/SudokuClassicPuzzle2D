import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../data/app_state.dart';
import '../ui/widgets.dart';
import 'rewarded_ads.dart';

/// Puts a banner ad under [child] (the game tool bar). Until an ad has
/// loaded - or with no internet - only [child] is shown, unchanged.
/// When the banner shows, it takes over the bottom system-bar inset.
///
/// Google Play Families policy: the ad must never look like the game. It sits
/// on a plain grey strip (not the game's blue), is labelled "Advertisement",
/// and is kept apart from the game buttons by a gap.
class BannerBelow extends StatefulWidget {
  const BannerBelow({super.key, required this.child});

  final Widget child;

  @override
  State<BannerBelow> createState() => _BannerBelowState();
}

class _BannerBelowState extends State<BannerBelow> {
  BannerAd? _ad;
  bool _loaded = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (AppScope.of(context).bannerAds) _load();
  }

  Future<void> _load() async {
    try {
      await initMobileAds();
    } catch (_) {
      return;
    }
    if (!mounted) return;
    final ad = BannerAd(
      adUnitId: AdConfig.bannerUnitId,
      size: AdSize.banner,
      request: const AdRequest(nonPersonalizedAds: true),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          if (mounted) setState(() => _loaded = true);
        },
        onAdFailedToLoad: (ad, _) {
          ad.dispose();
          if (mounted) setState(() => _ad = null);
        },
      ),
    );
    _ad = ad;
    ad.load();
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (ad == null || !_loaded) return widget.child;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final dark = chromeOf(context).dark;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        MediaQuery.removePadding(context: context, removeBottom: true, child: widget.child),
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
                width: ad.size.width.toDouble(),
                height: ad.size.height.toDouble(),
                child: AdWidget(ad: ad),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
