import 'dart:convert';

import 'package:http/http.dart' as http;

import 'storage.dart';

/// Remote config with baked-in defaults. Fetch is optional and cached; the
/// app never depends on the network. Values are read via typed getters.
class RemoteConfig {
  RemoteConfig(this.defaults, {Storage? storage, this.url, http.Client? client})
      : _storage = storage,
        _client = client ?? http.Client() {
    final cached = storage?.getString(_cacheKey);
    if (cached != null) {
      try {
        _remote = Map<String, dynamic>.from(jsonDecode(cached) as Map);
      } catch (_) {}
    }
  }

  static const _cacheKey = 'core.remote_config';
  final Map<String, dynamic> defaults;
  final Storage? _storage;
  final String? url;
  final http.Client _client;
  Map<String, dynamic> _remote = {};

  Future<void> refresh() async {
    if (url == null) return;
    try {
      final r = await _client.get(Uri.parse(url!)).timeout(const Duration(seconds: 6));
      if (r.statusCode == 200) {
        _remote = Map<String, dynamic>.from(jsonDecode(r.body) as Map);
        await _storage?.setString(_cacheKey, r.body);
      }
    } catch (_) {/* keep defaults/cache */}
  }

  dynamic _get(String k) => _remote.containsKey(k) ? _remote[k] : defaults[k];
  int getInt(String k, [int d = 0]) => (_get(k) as num?)?.toInt() ?? d;
  bool getBool(String k, [bool d = false]) => (_get(k) as bool?) ?? d;
  String getString(String k, [String d = '']) => (_get(k) as String?) ?? d;
}
