import 'package:chess/core/ads/ad_service.dart';
import 'package:chess/core/ads/ad_telemetry.dart';
import 'package:chess/core/ads/interstitial_policy.dart';
import 'package:chess/core/analytics/analytics.dart';
import 'package:chess/core/platform/apple_services.dart';
import 'package:chess/core/remote_config/remote_config.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Показ полноэкранных роликов и правила их частоты. Экраны обращаются
/// сюда, а загрузкой и показом управляет сервис рекламы.
///
/// Рекламы при открытии (холодный старт, возврат в приложение) нет ни на одной
/// платформе — намеренно: раздражает сильнее всего и портит отзывы. Без
/// нажатия человека реклама показывается только между партиями.
final class AdsCoordinator {
  AdsCoordinator({
    required this.service,
    required this.policy,
    required Analytics Function() analytics,
    TrackingConsent? tracking,
  }) : _analytics = analytics,
       _tracking = tracking,
       _telemetry = adTelemetry(analytics);

  final AdService service;
  final InterstitialPolicy policy;
  final Analytics Function() _analytics;
  final AdTelemetry _telemetry;
  bool _interstitialPending = false;

  /// До решения ATT полноэкранные показы пропускаются.
  final TrackingConsent? _tracking;

  /// Партия началась: самое время загрузить межстраничную на её конец.
  void onGameStarted() {
    if (policy.rules.enabled) service.preloadInterstitial();
  }

  void onGameFinished() => policy.onGameFinished();

  /// Партия закончилась и экран итога закрыт. Показывает межстраничную, если
  /// правила разрешают. Во время партии не вызывается.
  Future<bool> onBetweenGames() async {
    if (!service.isAvailable || _tracking?.isSettled == false) return false;
    final reason = _interstitialPending
        ? 'busy'
        : policy.skipReason(betweenGames: true);
    if (reason != null) {
      _telemetry('interstitial', 'skip', reason: reason);
      return false;
    }
    if (!service.isInterstitialReady) {
      _telemetry('interstitial', 'skip', reason: 'not_ready');
      service.preloadInterstitial();
      return false;
    }
    _interstitialPending = true;
    try {
      if (!policy.rules.enabled) return false;
      final shown = await service.showInterstitial();
      if (shown) {
        policy.onInterstitialShown();
        _analytics().send(const AnalyticsEvent('ad_interstitial'));
      }
      return shown;
    } finally {
      _interstitialPending = false;
      onGameStarted();
    }
  }

  /// Ролик с вознаграждением — только по нажатию человека. [placement] —
  /// за что награда: `style`, `hint`, `rematch`.
  Future<RewardOutcome> showRewarded(String placement) async {
    _analytics().send(
      AnalyticsEvent('ad_reward_request', {'placement': placement}),
    );
    // Показ и награда доступны при любом ответе на ATT.
    if (_tracking?.isSettled == false) return RewardOutcome.failed;
    final outcome = await service.showRewarded(placement);
    if (outcome == RewardOutcome.rewarded) policy.onRewardedWatched();
    _analytics().send(
      AnalyticsEvent('ad_reward_result', {
        'placement': placement,
        'outcome': outcome.name,
      }),
    );
    return outcome;
  }
}

/// Счётчики частоты живут всю сессию и не сбрасываются, когда меняются
/// настройки метрики или конфиг.
final adSessionStartProvider = Provider<DateTime>((ref) => DateTime.now());

final interstitialPolicyProvider = Provider<InterstitialPolicy>((ref) {
  final policy = InterstitialPolicy(
    rules: ref.read(remoteConfigProvider).interstitial,
    sessionStart: ref.read(adSessionStartProvider),
  );
  ref.listen(
    remoteConfigProvider.select((c) => c.interstitial),
    (_, rules) => policy.rules = rules,
  );
  return policy;
});

final adsCoordinatorProvider = Provider<AdsCoordinator>(
  (ref) => AdsCoordinator(
    service: ref.watch(adServiceProvider),
    policy: ref.watch(interstitialPolicyProvider),
    analytics: () =>
        ref.mounted ? ref.read(analyticsProvider) : const NoAnalytics(),
    tracking: ref.watch(trackingConsentProvider),
  ),
);
