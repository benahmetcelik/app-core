import 'dart:convert';
import 'dart:math';

import 'package:app_core/app_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:in_app_purchase/in_app_purchase.dart' show ProductDetails;
import 'package:shared_preferences/shared_preferences.dart';

Future<Storage> store() async {
  SharedPreferences.setMockInitialValues({});
  return Storage.open();
}

void main() {
  group('AdPolicy', () {
    test('first 2 sessions ad-free, 10 min interval, 3/day, removal, screen off', () async {
      var t = DateTime(2026, 12, 5, 10);
      final p = AdPolicy(const AdPolicyConfig(), await store(), now: () => t);
      p.registerSessionStart();
      expect(p.check(adsRemoved: false), AdBlock.tooEarly);
      p.registerSessionStart();
      expect(p.check(adsRemoved: false), AdBlock.tooEarly);
      p.registerSessionStart();
      expect(p.check(adsRemoved: false), AdBlock.none);
      expect(p.check(adsRemoved: true), AdBlock.adsRemoved);
      expect(p.check(adsRemoved: false, screenOn: false), AdBlock.screenOff);
      expect(p.check(adsRemoved: false, foreground: false), AdBlock.notForeground);
      p.recordShown();
      t = t.add(const Duration(minutes: 9));
      expect(p.check(adsRemoved: false), AdBlock.interval);
      t = t.add(const Duration(minutes: 2));
      expect(p.check(adsRemoved: false), AdBlock.none);
      p.recordShown();
      t = t.add(const Duration(minutes: 11));
      p.recordShown();
      t = t.add(const Duration(minutes: 11));
      expect(p.check(adsRemoved: false), AdBlock.dailyCap);
      t = t.add(const Duration(days: 1));
      expect(p.check(adsRemoved: false), AdBlock.none);
    });

    test('state persists across loads', () async {
      final s = await store();
      final t = DateTime(2026, 12, 5);
      final a = AdPolicy(const AdPolicyConfig(minSessions: 0), s, now: () => t)..registerSessionStart();
      a.recordShown();
      final b = AdPolicy(const AdPolicyConfig(minSessions: 0), s, now: () => t)..load();
      expect(b.check(adsRemoved: false), AdBlock.interval);
    });
  });

  group('Entitlements', () {
    test('implication, persistence, rewarded expiry', () async {
      final s = await store();
      var t = DateTime(2026, 1, 1);
      final e = Entitlements(s, implies: {'pro': {'remove_ads'}}, now: () => t);
      expect(e.owns('remove_ads'), false);
      await e.grant('pro');
      expect(e.owns('remove_ads'), true);
      expect(Entitlements(s, implies: {'pro': {'remove_ads'}}).owns('pro'), true);
      await e.grantRewarded(const Duration(hours: 24));
      t = t.add(const Duration(hours: 23));
      expect(e.rewardedActive, true);
      t = t.add(const Duration(hours: 2));
      expect(e.rewardedActive, false);
    });
    test('restore adds ids', () async {
      final e = Entitlements(await store());
      await e.restore(['x']);
      expect(e.owns('x'), true);
    });
  });

  group('RemoteConfig', () {
    test('defaults, remote override, cache', () async {
      final s = await store();
      final client = MockClient((_) async => http.Response(jsonEncode({'a': 5}), 200));
      final rc = RemoteConfig({'a': 1, 'b': 2}, storage: s, url: 'https://x/y.json', client: client);
      expect(rc.getInt('a'), 1);
      await rc.refresh();
      expect(rc.getInt('a'), 5);
      expect(rc.getInt('b'), 2);
      expect(RemoteConfig({'a': 1}, storage: s).getInt('a'), 5);
    });
    test('network failure keeps defaults', () async {
      final rc = RemoteConfig({'a': 1}, url: 'https://x', client: MockClient((_) async => throw Exception('x')));
      await rc.refresh();
      expect(rc.getInt('a'), 1);
    });
  });

  group('Localizer', () {
    test('en/tr core key parity and fallback', () async {
      final en = Localizer.coreStrings['en']!.keys.toSet();
      final tr = Localizer.coreStrings['tr']!.keys.toSet();
      expect(en, tr);
      final l = Localizer(await store(), app: {'en': {'a': 'A'}, 'tr': {}});
      await l.setPreference('tr');
      expect(l.t('a'), 'A');
      expect(l.t('core.settings'), 'Ayarlar');
      expect(l.t('missing'), 'missing');
      expect(l.t('core.gate_body', {'a': '1', 'b': '2'}), contains('1 + 2'));
    });
  });

  group('CrossPromo', () {
    final feed = jsonEncode({
      'version': 1,
      'games': [
        {'id': 'a', 'active': true, 'bundleId': 'com.x.a', 'playStore': true, 'appStoreId': '123', 'icon': 'icons/a.png', 'title': {'en': 'A'}, 'tagline': {'en': 'ta'}},
        {'id': 'me', 'active': true, 'bundleId': 'com.x.me', 'icon': 'icons/me.png', 'title': {'en': 'Me'}, 'tagline': {'en': ''}},
        {'id': 'off', 'active': false, 'bundleId': 'com.x.off', 'icon': 'i', 'title': {'en': 'Off'}, 'tagline': {'en': ''}},
      ],
    });
    test('parse excludes self + inactive, builds store links', () {
      final p = CrossPromo(selfBundleId: 'com.x.me');
      final g = p.parse(feed);
      expect(g.map((e) => e.id), ['a']);
      expect(g.first.storeUri(ios: true).toString(), 'https://apps.apple.com/app/id123');
      expect(g.first.storeUri(ios: false).toString(), contains('id=com.x.a'));
      expect(p.feedUrl, contains('benahmetcelik/recommended-games/main/games.json'));
    });
    test('load falls back to cache offline', () async {
      final s = await store();
      await s.setString('core.promo_feed', feed);
      final p = CrossPromo(selfBundleId: 'me', storage: s, client: MockClient((_) async => throw Exception('off')));
      expect((await p.load()).length, greaterThanOrEqualTo(1));
    });
  });

  testWidgets('parental gate blocks wrong answers and passes the right one', (t) async {
    final l = Localizer(await store());
    bool? result;
    await t.pumpWidget(MaterialApp(
      home: Builder(builder: (c) => TextButton(onPressed: () async => result = await ParentalGate.ask(c, l, random: Random(1)), child: const Text('go'))),
    ));
    await t.tap(find.text('go'));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('gate_input')), '1');
    await t.tap(find.byKey(const Key('gate_ok')));
    await t.pumpAndSettle();
    expect(find.text(l.t('core.gate_wrong')), findsOneWidget);
    final body = tester(t);
    final m = RegExp(r'(\d+) \+ (\d+)').firstMatch(body)!;
    await t.enterText(find.byKey(const Key('gate_input')), '${int.parse(m[1]!) + int.parse(m[2]!)}');
    await t.tap(find.byKey(const Key('gate_ok')));
    await t.pumpAndSettle();
    expect(result, true);
  });

  testWidgets('privacy screen shows body', (t) async {
    final l = Localizer(await store());
    await t.pumpWidget(MaterialApp(home: PrivacyScreen(l10n: l)));
    expect(find.text(l.t('core.privacy_body')), findsOneWidget);
  });

  test('IapService.priceOf is null until products load, then the store price', () async {
    final e = Entitlements(await store());
    final iap = IapService(e, productIds: {'x_remove_ads'});
    expect(iap.priceOf('x_remove_ads'), isNull);
    iap.products = {
      'x_remove_ads': ProductDetails(id: 'x_remove_ads', title: 'R', description: 'd', price: r'$2.99', rawPrice: 2.99, currencyCode: 'USD'),
    };
    expect(iap.priceOf('x_remove_ads'), r'$2.99');
  });

  testWidgets('settings shows no placeholder while the store price is unknown', (t) async {
    final s = await store();
    final l = Localizer(s);
    final iap = IapService(Entitlements(s), productIds: {'x_remove_ads'});
    await t.pumpWidget(MaterialApp(
      home: CoreSettingsScreen(
        l10n: l,
        iap: iap,
        ads: AdService(AdPolicy(const AdPolicyConfig(), s)),
        crossPromo: CrossPromo(selfBundleId: 'x'),
        removeAdsId: 'x_remove_ads',
        adsRemoved: () => false,
      ),
    ));
    expect(find.text('…'), findsNothing);
    expect(find.byKey(const Key('price_remove_ads')), findsNothing);
    iap.products = {
      'x_remove_ads': ProductDetails(id: 'x_remove_ads', title: 'R', description: 'd', price: r'$2.99', rawPrice: 2.99, currencyCode: 'USD'),
    };
    iap.notifyListeners();
    await t.pump();
    expect(find.text(r'$2.99'), findsOneWidget);
  });
}

String tester(WidgetTester t) => t.widgetList<Text>(find.byType(Text)).map((e) => e.data ?? '').firstWhere((s) => s.contains(' + '));
