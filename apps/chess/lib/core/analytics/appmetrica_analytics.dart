import 'dart:async';

import 'package:appmetrica_plugin/appmetrica_plugin.dart';
import 'package:chess/core/analytics/analytics.dart';
import 'package:flutter/foundation.dart';

/// AppMetrica: кабинет тот же, что у РСЯ, и работает без сервисов Google.
/// SDK поднимается перед первым событием, а не на старте.
final class AppMetricaAnalytics implements Analytics {
  AppMetricaAnalytics({required String apiKey}) : _apiKey = apiKey;

  final String _apiKey;
  Future<void>? _activation;

  /// SDK уже поднят в этом процессе: выключенный переключатель должен его
  /// остановить, а не просто перестать слать события.
  static bool activated = false;

  static Future<void> stop() async {
    if (!activated) return;
    try {
      await AppMetrica.setDataSendingEnabled(false);
    } catch (_) {}
  }

  bool get _supportedPlatform =>
      defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;

  @override
  void send(AnalyticsEvent event) => unawaited(_send(event));

  Future<void> _send(AnalyticsEvent event) async {
    if (!_supportedPlatform || _apiKey.isEmpty) return;
    try {
      // Упавшая активация не должна отключать метрику до перезапуска.
      _activation ??= AppMetrica.activate(AppMetricaConfig(_apiKey, locationTracking: false))
          .then((_) {
            activated = true;
            return AppMetrica.setDataSendingEnabled(true);
          })
          .catchError((Object e) {
            _activation = null;
            throw e;
          });
      await _activation;
      await AppMetrica.reportEventWithMap(event.name, event.params);
    } catch (_) {
      // Метрика не повод ронять приложение.
    }
  }
}
