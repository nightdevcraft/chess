import 'dart:async';

import 'package:appmetrica_plugin/appmetrica_plugin.dart';
import 'package:chess/core/analytics/analytics.dart';

/// AppMetrica: кабинет тот же, что у РСЯ, и работает без сервисов Google.
/// SDK поднимается перед первым событием, а не на старте.
final class AppMetricaAnalytics implements Analytics {
  AppMetricaAnalytics({required String apiKey, required this.ready}) : _apiKey = apiKey;

  final Future<void> ready;
  final String _apiKey;
  bool _closed = false;

  void close() => _closed = true;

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

  @override
  void send(AnalyticsEvent event) => unawaited(_send(event));

  Future<void> _send(AnalyticsEvent event) async {
    // Ключ пуст везде, где метрики нет ([Distribution.metrica]): на macOS SDK
    // не вызывается ни разу.
    if (_apiKey.isEmpty) return;
    try {
      await ready;
      if (_closed) return;
      // Упавшая активация не должна отключать метрику до перезапуска.
      _activation ??= AppMetrica.activate(AppMetricaConfig(_apiKey, locationTracking: false))
          .then((_) {
            activated = true;
            if (!_closed) return AppMetrica.setDataSendingEnabled(true);
          })
          .catchError((Object e) {
            _activation = null;
            throw e;
          });
      await _activation;
      if (_closed) return;
      await AppMetrica.reportEventWithMap(event.name, event.params);
    } catch (_) {
      // Метрика не повод ронять приложение.
    }
  }
}
