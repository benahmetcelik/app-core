import '../clock.dart';
import '../storage.dart';

/// NaturalBreak-style interstitial caps. Pure logic, no SDK: unit tested.
class AdPolicyConfig {
  const AdPolicyConfig({
    this.minIntervalMinutes = 10,
    this.maxPerDay = 3,
    this.minSessions = 2,
    this.minSessionMinutes = 0,
  });
  final int minIntervalMinutes;
  final int maxPerDay;

  /// Sessions that must have been *completed* before the first ad (first 2 sessions are ad-free).
  final int minSessions;
  final int minSessionMinutes;
}

enum AdBlock { none, adsRemoved, tooEarly, interval, dailyCap, screenOff, notForeground }

class AdPolicy {
  AdPolicy(this.config, this._storage, {Now now = systemNow}) : _now = now;
  final AdPolicyConfig config;
  final Storage? _storage;
  final Now _now;

  int _lastShownMs = 0;
  int _dayKey = 0;
  int _shownToday = 0;
  int sessionsStarted = 0;

  static String _k(String s) => 'core.ad.$s';

  void load() {
    final s = _storage;
    if (s == null) return;
    _lastShownMs = s.getInt(_k('last'));
    _dayKey = s.getInt(_k('day'));
    _shownToday = s.getInt(_k('count'));
    sessionsStarted = s.getInt(_k('sessions'));
  }

  int _today() {
    final n = _now();
    return n.year * 10000 + n.month * 100 + n.day;
  }

  void registerSessionStart() {
    sessionsStarted++;
    _storage?.setInt(_k('sessions'), sessionsStarted);
  }

  /// Why an ad cannot show now ([AdBlock.none] means it may).
  AdBlock check({
    required bool adsRemoved,
    bool screenOn = true,
    bool foreground = true,
    int sessionMinutes = 9999,
  }) {
    if (adsRemoved) return AdBlock.adsRemoved;
    if (!screenOn) return AdBlock.screenOff;
    if (!foreground) return AdBlock.notForeground;
    // "never in first 2 sessions": session 1 and 2 are ad-free, ads start in session 3.
    if (sessionsStarted <= config.minSessions) return AdBlock.tooEarly;
    if (sessionMinutes < config.minSessionMinutes) return AdBlock.tooEarly;
    final now = _now();
    if (_lastShownMs != 0 &&
        now.millisecondsSinceEpoch - _lastShownMs < config.minIntervalMinutes * 60000) {
      return AdBlock.interval;
    }
    final shown = _dayKey == _today() ? _shownToday : 0;
    if (shown >= config.maxPerDay) return AdBlock.dailyCap;
    return AdBlock.none;
  }

  void recordShown() {
    final now = _now();
    if (_dayKey != _today()) {
      _dayKey = _today();
      _shownToday = 0;
    }
    _shownToday++;
    _lastShownMs = now.millisecondsSinceEpoch;
    _storage
      ?..setInt(_k('last'), _lastShownMs)
      ..setInt(_k('day'), _dayKey)
      ..setInt(_k('count'), _shownToday);
  }
}
