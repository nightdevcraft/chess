import 'dart:async';

import 'package:chess/core/ads/ad_service.dart';
import 'package:chess/core/ads/ad_telemetry.dart';
import 'package:chess/core/config/app_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:yandex_mobileads/mobile_ads.dart';

/// Реклама РСЯ. SDK поднимается при первой надобности, а не на старте.
final class YandexAdService implements AdService {
  YandexAdService({
    required this.units,
    this.ready,
    this.rewardedOnly = false,
    this.telemetry = ignoreAdTelemetry,
  });

  /// Только ролики за награду: межстраничная не грузится и не показывается
  /// (дев-сборки).
  final bool rewardedOnly;

  final Future<void>? ready;
  final AdUnits units;
  final AdTelemetry telemetry;

  Future<void>? _init;
  InterstitialAd? _interstitial;
  Future<void>? _interstitialLoading;
  bool _showing = false;
  bool _disposed = false;

  /// Сервис создаётся только там, где реклама есть ([AppConfig.adsEnabled]):
  /// на macOS и в сборках без рекламы на его месте [NoAdService].
  @override
  bool get isAvailable => !_disposed;

  @override
  bool get isInterstitialReady =>
      !_disposed && !_showing && _interstitial != null;

  /// Все форматы ждут один запуск SDK. Локальный таймаут оставляет SDK
  /// возможность завершить инициализацию к следующему запросу.
  Future<void> ensureInitialized() async {
    await ready;
    if (_disposed) throw StateError('Ad service disposed');
    return _init ??= YandexAds.initialize().timeout(_loadTimeout).catchError((
      Object e,
    ) {
      _init = null;
      throw e;
    });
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
  static Future<bool> _awaitClose(
    Future<void> closed,
    bool Function() shown,
  ) async {
    final done = Completer<bool>();
    void finish(bool fromCallback) {
      if (!done.isCompleted) done.complete(fromCallback);
    }

    final android = defaultTargetPlatform == TargetPlatform.android;
    Timer? stale;
    void arm() {
      stale?.cancel();
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        stale = Timer(_staleGrace, () {
          // На iOS видимая реклама не меняет lifecycle.
          if (android || !shown()) finish(false);
        });
      }
    }

    final lifecycle = AppLifecycleListener(onStateChange: (_) => arm());
    arm();
    unawaited(closed.then((_) => finish(true)));
    try {
      return await done.future;
    } finally {
      stale?.cancel();
      lifecycle.dispose();
    }
  }

  Future<void> _destroy(Future<void> Function()? destroy, String format) async {
    try {
      await destroy?.call();
    } catch (error) {
      telemetry(format, 'cleanup_failed', reason: adErrorReason(error));
    }
  }

  /// SDK оставляет запрос активным после Future.timeout. У каждого запроса
  /// свой загрузчик, который освобождается при любом исходе.
  Future<T> _load<T>({
    required Future<T> Function() request,
    required Duration timeout,
    required void Function() destroyLoader,
    required Future<void> Function(T) destroyAd,
    required String format,
  }) async {
    var expired = false;
    try {
      final loading = request().then((ad) async {
        if (expired) await _destroy(() => destroyAd(ad), format);
        return ad;
      });
      return await loading.timeout(
        timeout,
        onTimeout: () {
          expired = true;
          throw TimeoutException('Yandex Mobile Ads load', timeout);
        },
      );
    } finally {
      destroyLoader();
    }
  }

  @override
  void preloadInterstitial() {
    if (_disposed || rewardedOnly || _interstitial != null) return;
    _interstitialLoading ??= _loadInterstitial().whenComplete(() {
      _interstitialLoading = null;
    });
  }

  Future<void> _loadInterstitial() async {
    const format = 'interstitial';
    telemetry(format, 'load_request');
    try {
      await ensureInitialized();
      if (_disposed) return;
      final loader = InterstitialAdLoader();
      final ad = await _load<InterstitialAd>(
        request: () =>
            loader.loadAd(adRequest: AdRequest(adUnitId: units.interstitial)),
        timeout: const Duration(seconds: 20),
        destroyLoader: loader.destroy,
        destroyAd: (ad) => ad.destroy(),
        format: format,
      );
      if (_disposed) {
        await _destroy(ad.destroy, format);
        return;
      }
      _interstitial = ad;
      telemetry(format, 'loaded');
    } catch (error) {
      telemetry(format, 'load_failed', reason: adErrorReason(error));
    }
  }

  @override
  Future<bool> showInterstitial() async {
    const format = 'interstitial';
    final ad = _interstitial;
    if (!isInterstitialReady || ad == null) {
      telemetry(format, 'skip', reason: _showing ? 'busy' : 'not_ready');
      return false;
    }
    _interstitial = null;
    _showing = true;
    final events = _FullscreenEvents(
      (stage, {reason}) => telemetry(format, stage, reason: reason),
    );
    try {
      await ad.setAdEventListener(
        eventListener: InterstitialAdEventListener(
          onAdShown: events.onShown,
          onAdDismissed: () => events.close('dismissed'),
          onAdFailedToShow: (error) =>
              events.close('show_failed', reason: adErrorReason(error)),
          onAdImpression: (_) => events.onImpression(),
        ),
      );
      telemetry(format, 'show_request');
      await ad.show();
      if (!await _awaitClose(events.closed.future, () => events.shown)) {
        events.close('show_timeout');
      }
    } catch (error) {
      events.close('show_failed', reason: adErrorReason(error));
    } finally {
      await _destroy(ad.destroy, format);
      _showing = false;
    }
    return events.shown;
  }

  @override
  Future<RewardOutcome> showRewarded(String placement) async {
    const format = 'rewarded';
    void record(String stage, {String? reason}) =>
        telemetry(format, stage, placement: placement, reason: reason);
    if (_disposed || _showing) {
      record('skip', reason: _showing ? 'busy' : 'unavailable');
      return RewardOutcome.failed;
    }
    _showing = true;
    RewardedAd? ad;
    final events = _FullscreenEvents(record);
    try {
      record('load_request');
      await ensureInitialized();
      if (_disposed) return RewardOutcome.failed;
      final loader = RewardedAdLoader();
      ad = await _load<RewardedAd>(
        request: () =>
            loader.loadAd(adRequest: AdRequest(adUnitId: units.rewarded)),
        timeout: _loadTimeout,
        destroyLoader: loader.destroy,
        destroyAd: (ad) => ad.destroy(),
        format: format,
      );
      if (_disposed) return RewardOutcome.failed;
      record('loaded');
      await ad.setAdEventListener(
        eventListener: RewardedAdEventListener(
          onAdShown: events.onShown,
          onRewarded: (_) => events.onRewarded(),
          onAdDismissed: () => events.close('dismissed'),
          onAdFailedToShow: (error) =>
              events.close('show_failed', reason: adErrorReason(error)),
          onAdImpression: (_) => events.onImpression(),
        ),
      );
      record('show_request');
      await ad.show();
      if (!await _awaitClose(events.closed.future, () => events.shown)) {
        events.close('show_timeout');
      }
    } catch (error) {
      events.close(
        ad == null ? 'load_failed' : 'show_failed',
        reason: adErrorReason(error),
      );
    } finally {
      await _destroy(ad?.destroy, format);
      _showing = false;
    }
    if (events.rewarded) return RewardOutcome.rewarded;
    return events.dismissed ? RewardOutcome.dismissed : RewardOutcome.failed;
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    final ad = _interstitial;
    _interstitial = null;
    await _destroy(ad?.destroy, 'interstitial');
  }
}

final class _FullscreenEvents {
  _FullscreenEvents(this.record);

  final void Function(String stage, {String? reason}) record;
  final closed = Completer<void>();
  bool shown = false;
  bool rewarded = false;
  bool dismissed = false;
  bool _impression = false;

  void onShown() {
    if (closed.isCompleted || shown) return;
    shown = true;
    record('shown');
  }

  void onRewarded() {
    if (closed.isCompleted || rewarded) return;
    rewarded = true;
    record('rewarded');
  }

  void onImpression() {
    if (closed.isCompleted || _impression) return;
    _impression = true;
    record('impression');
  }

  void close(String stage, {String? reason}) {
    if (closed.isCompleted) return;
    dismissed = stage == 'dismissed' || (stage == 'show_timeout' && shown);
    closed.complete();
    record(stage, reason: reason);
  }
}
