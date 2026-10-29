import 'package:chess/core/ads/ad_rules.dart';

/// Решает, можно ли сейчас показать межстраничную рекламу.
///
/// Главное правило не настраивается: только между партиями, никогда во время
/// хода. Остальное — частота, задержка после запуска, пауза после ролика с
/// вознаграждением — приезжает правилами.
final class InterstitialPolicy {
  InterstitialPolicy({required this.rules, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now,
      _sessionStart = (clock ?? DateTime.now)();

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
  bool canShow({required bool betweenGames}) {
    if (!betweenGames || !rules.enabled) return false;
    if (_gamesFinished < rules.firstAfterGames) return false;
    if (_lastShown != null && _gamesFinished - _gamesAtLastShow < rules.everyGames) {
      return false;
    }
    if (rules.maxPerSession > 0 && _shownThisSession >= rules.maxPerSession) {
      return false;
    }
    final now = _clock();
    if (now.difference(_sessionStart) < rules.firstAfterLaunch) return false;
    final last = _lastShown;
    if (last != null && now.difference(last) < rules.minInterval) return false;
    final rewarded = _lastRewarded;
    if (rewarded != null && now.difference(rewarded) < rules.afterRewardedCooldown) {
      return false;
    }
    return true;
  }
}

/// Показ рекламы при открытии: только на холодном старте и не на первых
/// запусках.
bool shouldShowAppOpen({required AppOpenRules rules, required int launchCount, required bool coldStart}) =>
    rules.enabled && coldStart && launchCount > rules.skipFirstLaunches;
