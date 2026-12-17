import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../data/app_state.dart';
import '../ui/theme.dart';
import 'rewarded_ads.dart';

/// Puts a banner ad under [child] (the game tool bar). Until an ad has
/// loaded - or with no internet - only [child] is shown, unchanged.
/// When the banner shows, it takes over the bottom system-bar inset.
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
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        MediaQuery.removePadding(context: context, removeBottom: true, child: widget.child),
        Container(
          width: double.infinity,
          color: Brand.skyBottom,
          padding: EdgeInsets.only(top: 4, bottom: bottom + 4),
          alignment: Alignment.center,
          child: SizedBox(
            width: ad.size.width.toDouble(),
            height: ad.size.height.toDouble(),
            child: AdWidget(ad: ad),
          ),
        ),
      ],
    );
  }
}
