import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ad_policy.dart';

/// AdMob wrapper: non-personalized, child-directed flags on, UMP consent,
/// interstitials only through [naturalBreak] (policy capped).
class AdService {
  AdService(this.policy, {this.androidInterstitial = '', this.iosInterstitial = '', this.androidRewarded = '', this.iosRewarded = ''});

  final AdPolicy policy;
  final String androidInterstitial, iosInterstitial, androidRewarded, iosRewarded;

  // Google's public test unit ids, used until real ids are wired by monetize.
  static const _testInterstitialA = 'ca-app-pub-3940256099942544/1033173712';
  static const _testInterstitialI = 'ca-app-pub-3940256099942544/4411468910';
  static const _testRewardedA = 'ca-app-pub-3940256099942544/5224354917';
  static const _testRewardedI = 'ca-app-pub-3940256099942544/1712485313';

  bool _ready = false;
  InterstitialAd? _interstitial;
  bool get isMobile => !kIsWeb && (Platform.isAndroid || Platform.isIOS);
  bool get privacyOptionsRequired => _privacyRequired;
  bool _privacyRequired = false;

  String get _interstitialId => (Platform.isAndroid ? androidInterstitial : iosInterstitial).isNotEmpty
      ? (Platform.isAndroid ? androidInterstitial : iosInterstitial)
      : (Platform.isAndroid ? _testInterstitialA : _testInterstitialI);
  String get _rewardedId => (Platform.isAndroid ? androidRewarded : iosRewarded).isNotEmpty
      ? (Platform.isAndroid ? androidRewarded : iosRewarded)
      : (Platform.isAndroid ? _testRewardedA : _testRewardedI);

  Future<void> init({required bool adsRemoved}) async {
    if (!isMobile || adsRemoved) return;
    await MobileAds.instance.updateRequestConfiguration(RequestConfiguration(
      ageRestrictedTreatment: AgeRestrictedTreatment.child,
      maxAdContentRating: MaxAdContentRating.g,
    ));
    await _consent();
    await MobileAds.instance.initialize();
    _ready = true;
    _loadInterstitial();
  }

  Future<void> _consent() async {
    final done = Future<void>.value();
    try {
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(tagForUnderAgeOfConsent: true),
        () async {
          await ConsentForm.loadAndShowConsentFormIfRequired((_) {});
          _privacyRequired = await ConsentInformation.instance.getPrivacyOptionsRequirementStatus() ==
              PrivacyOptionsRequirementStatus.required;
        },
        (_) {},
      );
    } catch (_) {}
    await done;
  }

  Future<void> showPrivacyOptions() async {
    try {
      await ConsentForm.showPrivacyOptionsForm((_) {});
    } catch (_) {}
  }

  AdRequest get _request => const AdRequest(nonPersonalizedAds: true);

  void _loadInterstitial() {
    if (!_ready) return;
    InterstitialAd.load(
      adUnitId: _interstitialId,
      request: _request,
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (a) => _interstitial = a,
        onAdFailedToLoad: (_) => _interstitial = null,
      ),
    );
  }

  /// Show an interstitial at a natural pause if the caps allow it.
  /// Returns true when an ad was displayed.
  Future<bool> naturalBreak(String placement,
      {required bool adsRemoved, bool screenOn = true, bool foreground = true, int sessionMinutes = 9999}) async {
    if (!_ready) return false;
    final block = policy.check(
        adsRemoved: adsRemoved, screenOn: screenOn, foreground: foreground, sessionMinutes: sessionMinutes);
    final ad = _interstitial;
    if (block != AdBlock.none || ad == null) return false;
    _interstitial = null;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (a) {
        a.dispose();
        _loadInterstitial();
      },
      onAdFailedToShowFullScreenContent: (a, _) {
        a.dispose();
        _loadInterstitial();
      },
    );
    policy.recordShown();
    await ad.show();
    return true;
  }

  /// Opt-in rewarded ad. Reward grants ONLY an in-app benefit, never for installs.
  Future<bool> showRewarded() async {
    if (!isMobile) return false;
    if (!_ready) await init(adsRemoved: false);
    if (!_ready) return false;
    final done = Completer<bool>();
    RewardedAd.load(
      adUnitId: _rewardedId,
      request: _request,
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          var earned = false;
          ad.fullScreenContentCallback = FullScreenContentCallback(
            onAdDismissedFullScreenContent: (a) {
              a.dispose();
              if (!done.isCompleted) done.complete(earned);
            },
            onAdFailedToShowFullScreenContent: (a, _) {
              a.dispose();
              if (!done.isCompleted) done.complete(false);
            },
          );
          ad.show(onUserEarnedReward: (_, _) => earned = true);
        },
        onAdFailedToLoad: (_) => done.complete(false),
      ),
    );
    return done.future;
  }
}
