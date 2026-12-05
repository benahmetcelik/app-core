import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'storage.dart';

class PromoGame {
  PromoGame({required this.id, required this.bundleId, required this.title, required this.tagline, required this.icon, this.appStoreId = '', this.playStore = true, this.weight = 1});

  final String id, bundleId, appStoreId, icon;
  final Map<String, String> title, tagline;
  final bool playStore;
  final int weight;

  String titleFor(String lang) => title[lang] ?? title['en'] ?? id;
  String taglineFor(String lang) => tagline[lang] ?? tagline['en'] ?? '';

  /// Store URL for the current platform, or null when not listed there.
  Uri? storeUri({required bool ios}) {
    if (ios) return appStoreId.isEmpty ? null : Uri.parse('https://apps.apple.com/app/id$appStoreId');
    return playStore ? Uri.parse('https://play.google.com/store/apps/details?id=$bundleId') : null;
  }
}

/// Reads the shared WebKedi feed. Display-only: promotion never grants any reward.
class CrossPromo {
  CrossPromo({required this.selfBundleId, this.storage, http.Client? client, String? feedUrl})
      : _client = client ?? http.Client(),
        feedUrl = feedUrl ?? defaultFeed;

  static const defaultFeed = 'https://raw.githubusercontent.com/benahmetcelik/recommended-games/main/games.json';
  static const _cacheKey = 'core.promo_feed';
  final String selfBundleId;
  final Storage? storage;
  final http.Client _client;
  final String feedUrl;

  List<PromoGame> parse(String body) {
    final root = jsonDecode(body) as Map<String, dynamic>;
    final out = <PromoGame>[];
    for (final g in (root['games'] as List? ?? const [])) {
      final m = g as Map<String, dynamic>;
      if (m['active'] != true) continue;
      if (m['bundleId'] == selfBundleId) continue;
      Map<String, String> s(dynamic v) => (v as Map? ?? {}).map((k, v) => MapEntry('$k', '$v'));
      out.add(PromoGame(
        id: m['id'] as String,
        bundleId: m['bundleId'] as String,
        title: s(m['title']),
        tagline: s(m['tagline']),
        icon: 'https://raw.githubusercontent.com/benahmetcelik/recommended-games/main/${m['icon']}',
        appStoreId: (m['appStoreId'] ?? '') as String,
        playStore: (m['playStore'] ?? true) as bool,
        weight: (m['weight'] as num?)?.toInt() ?? 1,
      ));
    }
    return out;
  }

  Future<List<PromoGame>> load() async {
    try {
      final r = await _client.get(Uri.parse(feedUrl)).timeout(const Duration(seconds: 6));
      if (r.statusCode == 200) {
        final list = parse(r.body);
        await storage?.setString(_cacheKey, r.body);
        return _onThisPlatform(list);
      }
    } catch (_) {}
    final cached = storage?.getString(_cacheKey);
    if (cached != null) {
      try {
        return _onThisPlatform(parse(cached));
      } catch (_) {}
    }
    return const [];
  }

  List<PromoGame> _onThisPlatform(List<PromoGame> l) {
    if (kIsWeb) return l;
    final ios = Platform.isIOS;
    return l.where((g) => g.storeUri(ios: ios) != null).toList();
  }
}
