import 'dart:async';

import 'package:chess/core/analytics/analytics.dart';
import 'package:yandex_mobileads/mobile_ads.dart';

typedef AdTelemetry =
    void Function(
      String format,
      String stage, {
      String? placement,
      String? reason,
    });

void ignoreAdTelemetry(
  String format,
  String stage, {
  String? placement,
  String? reason,
}) {}

AdTelemetry adTelemetry(Analytics Function() analytics) =>
    (format, stage, {placement, reason}) => analytics().send(
      AnalyticsEvent(stage == 'impression' ? 'ad_impression' : 'ad_funnel', {
        'format': format,
        if (stage != 'impression') 'stage': stage,
        'placement': ?placement,
        'reason': ?reason,
      }),
    );

String adErrorReason(Object error) => switch (error) {
  AdRequestError(:final code) => 'sdk_$code',
  TimeoutException() => 'timeout',
  _ => error.runtimeType.toString(),
};
