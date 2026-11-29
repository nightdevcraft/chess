import 'dart:async';

import 'package:chess/core/analytics/appmetrica_analytics.dart';
import 'package:chess/core/config/app_config.dart';
import 'package:chess/core/platform/apple_services.dart';
import 'package:chess/core/settings/core_settings.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Одно событие метрики: имя и параметры ровно в том виде, в каком они уйдут
/// в кабинет. Список событий конкретной игры описывает приложение.
final class AnalyticsEvent {
  const AnalyticsEvent(this.name, [this.params = const {}]);

  final String name;
  final Map<String, Object> params;

  @override
  String toString() => '$name $params';
}

abstract interface class Analytics {
  /// Отправка ничего не ждёт: событие уходит в фоне.
  void send(AnalyticsEvent event);
}

final class NoAnalytics implements Analytics {
  const NoAnalytics();

  @override
  void send(AnalyticsEvent event) {}
}

/// Настоящая метрика — только в релизе, с ключом и при включённом
/// переключателе. Любое «нет» — заглушка, SDK не инициализируется.
final analyticsProvider = Provider<Analytics>((ref) {
  final enabled = ref.watch(coreSettingsProvider.select((s) => s.analyticsEnabled));
  final key = ref.watch(appConfigProvider).metricaApiKey;
  if (!enabled) unawaited(AppMetricaAnalytics.stop());
  if (!enabled || !kReleaseMode || key.isEmpty) return const NoAnalytics();
  final analytics = AppMetricaAnalytics(apiKey: key, ready: ref.watch(trackingConsentProvider).whenSettled);
  ref.onDispose(analytics.close);
  return analytics;
});

/// Ошибка в метрику событием `app_error`: где, тип и начало сообщения.
/// Не больше 20 за запуск — зацикленная ошибка не должна заспамить кабинет.
int _errorsSent = 0;

void reportAppError(Analytics analytics, Object error, StackTrace? stack, {String where = ''}) {
  if (_errorsSent >= 20) return;
  _errorsSent++;
  final text = error.toString();
  final top = stack?.toString().split('\n').firstWhere((l) => l.contains('package:chess'), orElse: () => '') ?? '';
  analytics.send(
    AnalyticsEvent('app_error', {
      'where': where,
      'type': error.runtimeType.toString(),
      'message': text.length > 150 ? text.substring(0, 150) : text,
      if (top.isNotEmpty) 'at': top.trim().length > 150 ? top.trim().substring(0, 150) : top.trim(),
    }),
  );
}
