import '../clock.dart';
import '../storage.dart';

/// Local entitlement store. A product id can imply others (pro => remove ads).
class Entitlements {
  Entitlements(this._storage, {this.implies = const {}, Now now = systemNow}) : _now = now {
    _owned = _storage?.getList(_k).toSet() ?? {};
    _rewardedUntilMs = _storage?.getInt(_rk) ?? 0;
  }

  static const _k = 'core.owned';
  static const _rk = 'core.rewarded_until';
  final Storage? _storage;
  final Map<String, Set<String>> implies;
  final Now _now;
  late Set<String> _owned;
  int _rewardedUntilMs = 0;

  bool owns(String id) {
    if (_owned.contains(id)) return true;
    return _owned.any((o) => implies[o]?.contains(id) ?? false);
  }

  Future<void> grant(String id) async {
    _owned.add(id);
    await _storage?.setList(_k, _owned.toList());
  }

  /// Restore replaces the owned set with what the store reports.
  Future<void> restore(Iterable<String> ids) async {
    for (final i in ids) {
      _owned.add(i);
    }
    await _storage?.setList(_k, _owned.toList());
  }

  Future<void> grantRewarded(Duration d) async {
    _rewardedUntilMs = _now().add(d).millisecondsSinceEpoch;
    await _storage?.setInt(_rk, _rewardedUntilMs);
  }

  bool get rewardedActive => _now().millisecondsSinceEpoch < _rewardedUntilMs;
  Duration get rewardedLeft =>
      rewardedActive ? Duration(milliseconds: _rewardedUntilMs - _now().millisecondsSinceEpoch) : Duration.zero;
}
