import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Adaptive, non-personalized banner. Renders nothing when ads are removed,
/// on non-mobile platforms, or until the ad has loaded. Place only on calm screens.
class CoreBanner extends StatefulWidget {
  const CoreBanner({super.key, required this.adsRemoved, this.androidUnit = '', this.iosUnit = ''});
  final bool adsRemoved;
  final String androidUnit, iosUnit;

  static const _testA = 'ca-app-pub-3940256099942544/9214589741';
  static const _testI = 'ca-app-pub-3940256099942544/2435281174';

  @override
  State<CoreBanner> createState() => _CoreBannerState();
}

class _CoreBannerState extends State<CoreBanner> {
  BannerAd? _ad;
  int _loadedWidth = 0;

  bool get _mobile => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  Future<void> _load(int width) async {
    if (!_mobile || widget.adsRemoved || width == _loadedWidth) return;
    _loadedWidth = width;
    final size = await AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(width);
    if (size == null || !mounted) return;
    final android = Platform.isAndroid;
    final unit = (android ? widget.androidUnit : widget.iosUnit).isNotEmpty
        ? (android ? widget.androidUnit : widget.iosUnit)
        : (android ? CoreBanner._testA : CoreBanner._testI);
    final old = _ad;
    final ad = BannerAd(
      adUnitId: unit,
      size: size,
      request: const AdRequest(nonPersonalizedAds: true),
      listener: BannerAdListener(
        onAdLoaded: (a) {
          if (mounted) setState(() => _ad = a as BannerAd);
          old?.dispose();
        },
        onAdFailedToLoad: (a, _) => a.dispose(),
      ),
    );
    await ad.load();
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.adsRemoved || !_mobile) return const SizedBox.shrink();
    return LayoutBuilder(builder: (context, c) {
      _load(c.maxWidth.truncate());
      final ad = _ad;
      if (ad == null) return const SizedBox.shrink();
      return SizedBox(width: ad.size.width.toDouble(), height: ad.size.height.toDouble(), child: AdWidget(ad: ad));
    });
  }
}
