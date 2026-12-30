import 'dart:async';

import 'package:chess/core/config/app_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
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
      values.firstWhere((v) => v.name == s, orElse: () => notDetermined);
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

/// Свой канал `<prefix>/apple` к Swift (`ChessApple.swift` на iOS,
/// `ChessApple.swift` на macOS), без пакетов. На Android и прочих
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
  Future<TrackingStatus> trackingStatus() async => _apple
      ? TrackingStatus.parse(await _call<String>('trackingStatus'))
      : TrackingStatus.notRequired;

  @override
  Future<TrackingStatus> requestTracking() async => _apple
      ? TrackingStatus.parse(await _call<String>('requestTracking'))
      : TrackingStatus.notRequired;

  @override
  Future<bool> requestReview() async =>
      await _call<bool>('requestReview') ?? false;
}

final appleServicesProvider = Provider<AppleServices>(
  (ref) => ChannelAppleServices(ref.watch(appConfigProvider)),
);

/// Запрашивает ATT после первого кадра в активном приложении. Реклама
/// и метрика ждут явного статуса, а игра запускается сразу.
final class TrackingConsent {
  TrackingConsent(
    this._apple, {
    required this.enabled,
    this.launchDelay = kTrackingLaunchDelay,
  }) {
    if (!enabled) _settled.complete();
  }

  final AppleServices _apple;
  final bool enabled;
  final Duration launchDelay;

  final _settled = Completer<void>();
  Future<void>? _launch;

  Future<void> get whenSettled => _settled.future;
  bool get isSettled => _settled.isCompleted;

  /// Единственный процесс запроса. При гонке с системным диалогом iOS
  /// может вернуть notDetermined даже без заметного перехода в фон.
  Future<void> askAtLaunch() => _launch ??= _askAtLaunch();

  Future<void> _askAtLaunch() async {
    if (isSettled) return;
    while (!isSettled) {
      await _untilResumed();
      // UIKit может активировать окно позже Flutter. Две отложенные
      // попытки дают сцене время без бесконечного опроса канала.
      for (final factor in const [1, 1, 1, 2, 4]) {
        await Future<void>.delayed(launchDelay * factor);
        if (!_isResumed) break;
        try {
          var status = await _apple.trackingStatus();
          if (status == TrackingStatus.notDetermined && _isResumed) {
            status = await _apple.requestTracking();
          }
          if (status != TrackingStatus.notDetermined) {
            _settled.complete();
            return;
          }
        } catch (_) {
          // Ошибка канала оставляет ATT неопределённым.
        }
      }

      if (!_isResumed) continue;
      await _until((s) => s != AppLifecycleState.resumed);
    }
  }

  static bool get _isResumed =>
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  static Future<void> _untilResumed() =>
      _until((s) => s == AppLifecycleState.resumed);

  static Future<void> _until(bool Function(AppLifecycleState) test) {
    final now = WidgetsBinding.instance.lifecycleState;
    if (now != null && test(now)) return Future.value();
    final done = Completer<void>();
    late final AppLifecycleListener listener;
    listener = AppLifecycleListener(
      onStateChange: (s) {
        if (!test(s)) return;
        listener.dispose();
        done.complete();
      },
    );
    return done.future;
  }
}

/// См. [TrackingConsent.launchDelay].
const kTrackingLaunchDelay = Duration(milliseconds: 800);

final trackingConsentProvider = Provider<TrackingConsent>(
  (ref) => TrackingConsent(
    ref.watch(appleServicesProvider),
    enabled: ref.watch(appConfigProvider).distribution.trackingPrompt,
  ),
);
