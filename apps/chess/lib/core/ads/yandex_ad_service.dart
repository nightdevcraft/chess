import 'dart:async';

import 'package:app_tracking_transparency/app_tracking_transparency.dart';
import 'package:chess/core/ads/ad_service.dart';
import 'package:chess/core/config/app_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:yandex_mobileads/mobile_ads.dart';

/// Реклама РСЯ. SDK поднимается при первой надобности, а не на старте.
final class YandexAdService implements AdService {
  YandexAdService({required this.units, this.rewardedOnly = false});

  /// Только ролики за награду: межстраничная и реклама при открытии не
  /// грузятся и не показываются (дев-сборки).
  final bool rewardedOnly;

  final AdUnits units;

  Future<void>? _init;
  InterstitialAdLoader? _interstitialLoader;
  InterstitialAd? _interstitial;
  Future<void>? _interstitialLoading;
  bool _showing = false;

  bool get _supportedPlatform =>
      defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;

  @override
  bool get isAvailable => _supportedPlatform;

  /// Упавшая инициализация не отключает рекламу до перезапуска. На iOS
  /// перед первой рекламой — системный вопрос «Разрешить отслеживание?»
  /// (App Tracking Transparency): задаётся один раз, ответ любой.
  Future<void> _ensureInit() =>
      _init ??= _askTracking().then((_) => YandexAds.initialize()).timeout(_loadTimeout).catchError((Object e) {
        _init = null;
        throw e;
      });

  static Future<void> _askTracking() async {
    if (defaultTargetPlatform != TargetPlatform.iOS) return;
    try {
      final status = await AppTrackingTransparency.trackingAuthorizationStatus;
      if (status == TrackingStatus.notDetermined) {
        await AppTrackingTransparency.requestTrackingAuthorization();
      }
    } catch (_) {
      // Нет ответа от системы — реклама всё равно работает, без IDFA.
    }
  }

  /// Без сети загрузка не должна висеть: кнопка «За ролик» ждёт не дольше.
  static const _loadTimeout = Duration(seconds: 8);

  /// Полноэкранная реклама закрыта, а SDK об этом не сообщил: сколько
  /// ждать, глядя на собственный экран приложения, прежде чем идти дальше.
  static const _staleGrace = Duration(seconds: 8);

  /// Ждать, пока полноэкранная реклама закроется ([closed]).
  ///
  /// Таймаута «по часам» нет: человек может заблокировать телефон посреди
  /// ролика или уйти по рекламной ссылке в браузер и вернуться через час —
  /// реклама в это время на месте, и выдёргивать её или считать ролик
  /// проваленным нельзя. Пока реклама на экране (или телефон заблокирован),
  /// наше приложение не в состоянии `resumed`, и это время не считается.
  /// Если же на экране снова приложение, а события о закрытии так и нет,
  /// реклама уже не видна — ждём [_staleGrace] и идём дальше.
  static Future<void> _awaitClose(Future<void> closed) async {
    final done = Completer<void>();
    void finish() {
      if (!done.isCompleted) done.complete();
    }

    Timer? stale;
    void arm() {
      stale?.cancel();
      stale = null;
      // На iOS реклама — экран поверх нашего, и приложение остаётся resumed:
      // там ждём только событий SDK.
      if (defaultTargetPlatform == TargetPlatform.android &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        stale = Timer(_staleGrace, finish);
      }
    }

    final lifecycle = AppLifecycleListener(onStateChange: (_) => arm());
    arm();
    unawaited(closed.then<void>((_) => finish(), onError: (Object _, StackTrace _) => finish()));
    try {
      await done.future;
    } finally {
      stale?.cancel();
      lifecycle.dispose();
    }
  }

  static void _complete(Completer<void> c) {
    if (!c.isCompleted) c.complete();
  }

  static Future<void> _destroy(Future<void> Function()? destroy) async {
    try {
      await destroy?.call();
    } catch (_) {}
  }

  @override
  void preloadInterstitial() {
    if (rewardedOnly) return;
    if (!_supportedPlatform || _interstitial != null) return;
    _interstitialLoading ??= _loadInterstitial().whenComplete(() {
      _interstitialLoading = null;
    });
  }

  Future<void> _loadInterstitial() async {
    try {
      await _ensureInit();
      final loader = _interstitialLoader ??= InterstitialAdLoader();
      _interstitial = await loader
          .loadAd(adRequest: AdRequest(adUnitId: units.interstitial))
          .timeout(const Duration(seconds: 20));
    } catch (_) {
      _interstitial = null;
    }
  }

  @override
  Future<bool> showInterstitial() async {
    if (rewardedOnly) return false;
    final ad = _interstitial;
    if (ad == null || _showing) {
      preloadInterstitial();
      return false;
    }
    _interstitial = null;
    _showing = true;
    var shown = false;
    // Закрытие и неудачный показ ловим своими колбэками, подписанными до
    // show(): ожидание из SDK подписывается позже и могло пропустить быстрый
    // onAdFailedToShow (протухшая реклама) — тогда экран «висел» до таймаута.
    final closed = Completer<void>();
    try {
      await ad.setAdEventListener(
        eventListener: InterstitialAdEventListener(
          onAdShown: () => shown = true,
          onAdDismissed: () => _complete(closed),
          onAdFailedToShow: (_) => _complete(closed),
        ),
      );
      await ad.show();
      await _awaitClose(closed.future);
      return shown;
    } catch (_) {
      return false;
    } finally {
      _showing = false;
      await _destroy(ad.destroy);
      preloadInterstitial();
    }
  }

  @override
  Future<bool> showAppOpen({Duration timeout = kAppOpenTimeout}) async {
    if (rewardedOnly) return false;
    if (!_supportedPlatform || _showing) return false;
    AppOpenAd? ad;
    try {
      await _ensureInit();
      ad = await AppOpenAdLoader().loadAd(adRequest: AdRequest(adUnitId: units.appOpen)).timeout(timeout);
      _showing = true;
      var shown = false;
      await ad.setAdEventListener(eventListener: AppOpenAdEventListener(onAdShown: () => shown = true));
      await ad.show();
      await _awaitClose(ad.waitForDismiss());
      return shown;
    } catch (_) {
      return false;
    } finally {
      _showing = false;
      await ad?.destroy();
    }
  }

  @override
  Future<RewardOutcome> showRewarded() async {
    if (!_supportedPlatform || _showing) return RewardOutcome.failed;
    // Занято сразу: второе нажатие, пока грузится первый ролик, не
    // запустит второй.
    _showing = true;
    RewardedAd? ad;
    // Вне try: награда, пришедшая до сбоя, не теряется.
    var rewarded = false;
    var failedToShow = false;
    final closed = Completer<void>();
    try {
      await _ensureInit();
      ad = await RewardedAdLoader().loadAd(adRequest: AdRequest(adUnitId: units.rewarded)).timeout(_loadTimeout);
      await ad.setAdEventListener(
        eventListener: RewardedAdEventListener(
          onRewarded: (_) => rewarded = true,
          onAdDismissed: () => _complete(closed),
          onAdFailedToShow: (_) {
            failedToShow = true;
            _complete(closed);
          },
        ),
      );
      await ad.show();
      await _awaitClose(closed.future);
      if (rewarded) return RewardOutcome.rewarded;
      return failedToShow ? RewardOutcome.failed : RewardOutcome.dismissed;
    } catch (_) {
      return rewarded ? RewardOutcome.rewarded : RewardOutcome.failed;
    } finally {
      _showing = false;
      await _destroy(ad?.destroy);
    }
  }

  @override
  Future<void> dispose() async {
    await _interstitial?.destroy();
    _interstitial = null;
  }
}
