import 'package:flutter/widgets.dart';

import 'ads/ad_policy.dart';
import 'ads/ad_service.dart';
import 'crosspromo.dart';
import 'iap/entitlements.dart';
import 'iap/iap_service.dart';
import 'localization.dart';
import 'remote_config.dart';
import 'storage.dart';

class AppCoreConfig {
  const AppCoreConfig({
    required this.bundleId,
    required this.removeAdsId,
    this.productIds = const {},
    this.consumableIds = const {},
    this.implies = const {},
    this.remoteDefaults = const {},
    this.remoteUrl,
    this.strings = const {},
    this.androidInterstitial = '',
    this.iosInterstitial = '',
    this.androidRewarded = '',
    this.iosRewarded = '',
  });
  final String bundleId, removeAdsId;
  final Set<String> productIds, consumableIds;
  final Map<String, Set<String>> implies;
  final Map<String, dynamic> remoteDefaults;
  final String? remoteUrl;
  final Map<String, Map<String, String>> strings;
  final String androidInterstitial, iosInterstitial, androidRewarded, iosRewarded;
}

/// Remote-config defaults shared by every app (baked in, overridable remotely).
const coreRemoteDefaults = <String, dynamic>{
  'ads.min_interval_min': 10,
  'ads.max_per_day': 3,
  'ads.min_sessions': 2,
  'rewarded.hours': 24,
};

/// One-call boot: storage, remote config, l10n, entitlements, IAP, ads, cross-promo.
class AppCore {
  AppCore._(this.config, this.storage, this.remote, this.l10n, this.entitlements, this.iap, this.adPolicy, this.ads, this.crossPromo);

  final AppCoreConfig config;
  final Storage storage;
  final RemoteConfig remote;
  final Localizer l10n;
  final Entitlements entitlements;
  final IapService iap;
  final AdPolicy adPolicy;
  final AdService ads;
  final CrossPromo crossPromo;

  /// Ads are removed by the remove-ads entitlement (or anything implying it).
  bool get adsRemoved => entitlements.owns(config.removeAdsId);

  static Future<AppCore> boot(AppCoreConfig c, {Storage? storage}) async {
    WidgetsFlutterBinding.ensureInitialized();
    final st = storage ?? await Storage.open();
    final core = assemble(c, st);
    // Network-touching work must never block the first frame.
    Future(() async {
      await core.remote.refresh();
      await core.iap.init();
      await core.ads.init(adsRemoved: core.adsRemoved);
    });
    return core;
  }

  /// Builds every service synchronously WITHOUT touching network, store or ad SDKs.
  /// [boot] uses it; apps use it in widget tests (no pending timers, no platform channels).
  static AppCore assemble(AppCoreConfig c, Storage st) {
    final remote = RemoteConfig({...coreRemoteDefaults, ...c.remoteDefaults}, storage: st, url: c.remoteUrl);
    final l10n = Localizer(st, app: c.strings);
    final ent = Entitlements(st, implies: c.implies);
    final iap = IapService(ent, productIds: c.productIds, consumableIds: c.consumableIds);
    final policy = AdPolicy(
      AdPolicyConfig(
        minIntervalMinutes: remote.getInt('ads.min_interval_min', 10),
        maxPerDay: remote.getInt('ads.max_per_day', 3),
        minSessions: remote.getInt('ads.min_sessions', 2),
      ),
      st,
    )..load();
    policy.registerSessionStart();
    final ads = AdService(policy,
        androidInterstitial: c.androidInterstitial,
        iosInterstitial: c.iosInterstitial,
        androidRewarded: c.androidRewarded,
        iosRewarded: c.iosRewarded);
    final promo = CrossPromo(selfBundleId: c.bundleId, storage: st);
    return AppCore._(c, st, remote, l10n, ent, iap, policy, ads, promo);
  }
}
