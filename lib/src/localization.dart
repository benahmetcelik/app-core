import 'package:flutter/material.dart';

import 'storage.dart';

/// Runtime-switchable en/tr localizer. Apps register their own string maps;
/// core strings are built in. Missing keys fall back to en, then the key.
class Localizer extends ChangeNotifier {
  Localizer(this._storage, {Map<String, Map<String, String>> app = const {}}) {
    for (final e in coreStrings.entries) {
      _tables[e.key] = {...e.value, ...(app[e.key] ?? const {})};
    }
    _pref = _storage?.getString(_key) ?? 'system';
  }

  static const _key = 'core.language';
  static const supported = ['en', 'tr'];
  final Storage? _storage;
  final Map<String, Map<String, String>> _tables = {};
  String _pref = 'system';

  String get preference => _pref;
  Map<String, Map<String, String>> get tables => _tables;

  String get code {
    if (_pref != 'system') return _pref;
    final sys = WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    return supported.contains(sys) ? sys : 'en';
  }

  Locale get locale => Locale(code);

  Future<void> setPreference(String p) async {
    _pref = p;
    await _storage?.setString(_key, p);
    notifyListeners();
  }

  String t(String key, [Map<String, String> args = const {}]) {
    var s = _tables[code]?[key] ?? _tables['en']?[key] ?? key;
    args.forEach((k, v) => s = s.replaceAll('{$k}', v));
    return s;
  }

  static const coreStrings = <String, Map<String, String>>{
    'en': {
      'core.settings': 'Settings',
      'core.language': 'Language',
      'core.language_system': 'System',
      'core.privacy': 'Privacy policy',
      'core.remove_ads': 'Remove ads',
      'core.restore': 'Restore purchases',
      'core.more_apps': 'More from WebKedi',
      'core.gate_title': 'Grown-ups only',
      'core.gate_body': 'Solve this to continue: {a} + {b} = ?',
      'core.gate_wrong': 'Not quite, try again',
      'core.cancel': 'Cancel',
      'core.ok': 'OK',
      'core.ads_privacy': 'Ad privacy options',
      'core.purchased': 'Purchased',
      'core.store_unavailable': 'Store unavailable',
      'core.privacy_title': 'Privacy',
      'core.privacy_body':
          'No account and no location. Ads are non-personalized. Purchases are handled by the store. What you create stays on this device.',
      'core.section_general': 'General',
      'core.section_purchases': 'Purchases',
      'core.section_about': 'About',
    },
    'tr': {
      'core.settings': 'Ayarlar',
      'core.language': 'Dil',
      'core.language_system': 'Sistem',
      'core.privacy': 'Gizlilik politikası',
      'core.remove_ads': 'Reklamları kaldır',
      'core.restore': 'Satın alımları geri yükle',
      'core.more_apps': 'WebKedi’den daha fazlası',
      'core.gate_title': 'Sadece yetişkinler',
      'core.gate_body': 'Devam etmek için çöz: {a} + {b} = ?',
      'core.gate_wrong': 'Olmadı, tekrar dene',
      'core.cancel': 'Vazgeç',
      'core.ok': 'Tamam',
      'core.ads_privacy': 'Reklam gizlilik seçenekleri',
      'core.purchased': 'Satın alındı',
      'core.store_unavailable': 'Mağaza kullanılamıyor',
      'core.privacy_title': 'Gizlilik',
      'core.privacy_body':
          'Hesap ve konum yok. Reklamlar kişiselleştirilmemiş. Satın alımları mağaza yönetir. Oluşturduklarınız bu cihazda kalır.',
      'core.section_general': 'Genel',
      'core.section_purchases': 'Satın alımlar',
      'core.section_about': 'Hakkında',
    },
  };
}
