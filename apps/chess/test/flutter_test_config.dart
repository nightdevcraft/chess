import 'dart:async';

import 'package:chess/features/events/seasonal_events.dart';

/// Для всех тестов: пропущенных сезонов нет — тесты ивентов опираются на
/// календарь 2026 года. Сам пропуск проверяет season_test.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  skippedSeasons = {};
  await testMain();
}
