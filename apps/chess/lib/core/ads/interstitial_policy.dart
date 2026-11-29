import 'package:chess/core/ads/ad_rules.dart';

/// Решает, можно ли сейчас показать межстраничную рекламу.
///
/// Главное правило не настраивается: только между партиями, никогда во время
/// хода. Остальное — частота, задержка после запуска, пауза после ролика с
/// вознаграждением — приезжает правилами.
final class InterstitialPolicy {
  InterstitialPolicy({
    required this.rules,
    DateTime Function()? clock,
    DateTime? sessionStart,
  }) : _clock = clock ?? DateTime.now,
       _sessionStart = sessionStart ?? (clock ?? DateTime.now)();

  InterstitialRules rules;
  final DateTime Function() _clock;
  final DateTime _sessionStart;

  int _gamesFinished = 0;
  int _shownThisSession = 0;
  int _gamesAtLastShow = 0;
  DateTime? _lastShown;
  DateTime? _lastRewarded;

  int get gamesFinished => _gamesFinished;

  int get shownThisSession => _shownThisSession;

  void onGameFinished() => _gamesFinished++;

  void onInterstitialShown() {
    _shownThisSession++;
    _lastShown = _clock();
    _gamesAtLastShow = _gamesFinished;
  }

  void onRewardedWatched() => _lastRewarded = _clock();

  /// [betweenGames] — вызывающий подтверждает, что партия не идёт. Это не
  /// формальность: без него `false` при любых правилах.
  bool canShow({required bool betweenGames}) =>
      skipReason(betweenGames: betweenGames) == null;

  String? skipReason({required bool betweenGames}) {
    if (!betweenGames) return 'in_game';
    if (!rules.enabled) return 'disabled';
    if (_gamesFinished < rules.firstAfterGames) return 'first_games';
    if (_lastShown != null &&
        _gamesFinished - _gamesAtLastShow < rules.everyGames) {
      return 'games_interval';
    }
    if (rules.maxPerSession > 0 && _shownThisSession >= rules.maxPerSession) {
      return 'session_cap';
    }
    final now = _clock();
    if (now.difference(_sessionStart) < rules.firstAfterLaunch) {
      return 'since_launch';
    }
    final last = _lastShown;
    if (last != null && now.difference(last) < rules.minInterval) {
      return 'time_interval';
    }
    final rewarded = _lastRewarded;
    if (rewarded != null &&
        now.difference(rewarded) < rules.afterRewardedCooldown) {
      return 'rewarded_cooldown';
    }
    return null;
  }
}
