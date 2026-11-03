import 'package:chess/core/config/app_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Разрешение на отслеживание (App Tracking Transparency).
enum TrackingStatus {
  notDetermined,
  restricted,
  denied,
  authorized,

  /// Спрашивать не нужно и нечего: macOS, iOS до 14, Android.
  notRequired;

  static TrackingStatus parse(String? s) =>
      values.firstWhere((v) => v.name == s, orElse: () => notRequired);
}

/// Системные службы Apple, которых нет в пакетах: ATT и окно оценки.
abstract interface class AppleServices {
  Future<TrackingStatus> trackingStatus();

  /// Системный запрос ATT. Если статус уже определён, система окна не
  /// показывает и сразу возвращает его.
  Future<TrackingStatus> requestTracking();

  /// Системное окно оценки. `false` — показать нечем. Покажет ли его система
  /// на самом деле, она не сообщает (у Apple свой лимит показов).
  Future<bool> requestReview();
}

/// Свой канал `<prefix>/apple` к Swift (`ChessApple.swift` на iOS и
/// macOS), без пакетов. На Android и прочих
/// платформах канал не вызывается вовсе.
final class ChannelAppleServices implements AppleServices {
  ChannelAppleServices(AppConfig config, {TargetPlatform? platform})
      : _channel = MethodChannel('${config.channelPrefix}/apple'),
        _platform = platform;

  final MethodChannel _channel;
  final TargetPlatform? _platform;

  bool get _apple {
    final p = _platform ?? defaultTargetPlatform;
    return p == TargetPlatform.iOS || p == TargetPlatform.macOS;
  }

  Future<T?> _call<T>(String method) async {
    if (!_apple) return null;
    try {
      return await _channel.invokeMethod<T>(method);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<TrackingStatus> trackingStatus() async => TrackingStatus.parse(await _call<String>('trackingStatus'));

  @override
  Future<TrackingStatus> requestTracking() async => TrackingStatus.parse(await _call<String>('requestTracking'));

  @override
  Future<bool> requestReview() async => await _call<bool>('requestReview') ?? false;
}

final appleServicesProvider = Provider<AppleServices>(
  (ref) => ChannelAppleServices(ref.watch(appConfigProvider)),
);

/// Запрос ATT ровно перед первым показом рекламы — ролика по нажатию или
/// первой межстраничной. Где он не нужен ([Distribution.trackingPrompt]),
/// ничего не делает. Ответ ни на что не влияет: реклама и награда — при
/// любом.
final class TrackingConsent {
  TrackingConsent(this._apple, {required this.enabled});

  final AppleServices _apple;
  final bool enabled;

  /// Спросить, если ещё не спрашивали. Ошибки не мешают показу рекламы.
  Future<void> askBeforeAd() async {
    if (!enabled) return;
    try {
      if (await _apple.trackingStatus() != TrackingStatus.notDetermined) return;
      await _apple.requestTracking();
    } catch (_) {
      // Без ответа реклама всё равно показывается — без IDFA.
    }
  }

}

final trackingConsentProvider = Provider<TrackingConsent>(
  (ref) => TrackingConsent(
    ref.watch(appleServicesProvider),
    enabled: ref.watch(appConfigProvider).distribution.trackingPrompt,
  ),
);
