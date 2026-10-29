import 'package:chess/core/ads/ad_service.dart';
import 'package:chess/core/ads/interstitial_policy.dart';
import 'package:chess/core/analytics/analytics.dart';
import 'package:chess/core/remote_config/remote_config.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Единственная точка, через которую приложение показывает рекламу. Экраны
/// не зовут SDK напрямую — только сюда, и правила частоты не обойти.
final class AdsCoordinator {
  AdsCoordinator({
    required this.service,
    required this.policy,
    required Analytics Function() analytics,
    required RemoteConfig Function() config,
  }) : _analytics = analytics,
       _config = config;

  final AdService service;
  final InterstitialPolicy policy;
  final Analytics Function() _analytics;
  final RemoteConfig Function() _config;

  /// Партия началась: самое время загрузить межстраничную на её конец.
  void onGameStarted() => service.preloadInterstitial();

  void onGameFinished() => policy.onGameFinished();

  /// Партия закончилась и экран итога закрыт. Показывает межстраничную, если
  /// правила разрешают. Во время партии не вызывается.
  Future<bool> onBetweenGames() async {
    if (!service.isAvailable) return false;
    if (!policy.canShow(betweenGames: true)) return false;
    final shown = await service.showInterstitial();
    if (shown) {
      policy.onInterstitialShown();
      _analytics().send(const AnalyticsEvent('ad_interstitial'));
    }
    return shown;
  }

  /// Ролик с вознаграждением — только по нажатию человека. [placement] —
  /// за что награда: `style`, `hint`, `rematch`.
  Future<RewardOutcome> showRewarded(String placement) async {
    _analytics().send(AnalyticsEvent('ad_reward_request', {'placement': placement}));
    final outcome = await service.showRewarded();
    if (outcome == RewardOutcome.rewarded) policy.onRewardedWatched();
    _analytics().send(AnalyticsEvent('ad_reward_result', {'placement': placement, 'outcome': outcome.name}));
    return outcome;
  }

  /// Реклама при открытии — только на холодном старте.
  Future<bool> onColdStart({required int launchCount}) async {
    if (!service.isAvailable) return false;
    final allowed = shouldShowAppOpen(rules: _config().appOpen, launchCount: launchCount, coldStart: true);
    if (!allowed) return false;
    final shown = await service.showAppOpen();
    if (shown) _analytics().send(const AnalyticsEvent('ad_app_open'));
    return shown;
  }
}

/// Счётчики частоты живут всю сессию и не сбрасываются, когда меняются
/// настройки метрики или конфиг.
final interstitialPolicyProvider = Provider<InterstitialPolicy>((ref) {
  final policy = InterstitialPolicy(rules: ref.read(remoteConfigProvider).interstitial);
  ref.listen(remoteConfigProvider.select((c) => c.interstitial), (_, rules) => policy.rules = rules);
  return policy;
});

final adsCoordinatorProvider = Provider<AdsCoordinator>(
  (ref) => AdsCoordinator(
    service: ref.watch(adServiceProvider),
    policy: ref.watch(interstitialPolicyProvider),
    analytics: () => ref.read(analyticsProvider),
    config: () => ref.read(remoteConfigProvider),
  ),
);
