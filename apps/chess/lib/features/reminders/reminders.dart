import 'dart:async';

import 'package:chess/core/notifications/local_notifications.dart';
import 'package:chess/core/settings/core_settings.dart';
import 'package:chess/core/storage/kv_store.dart';
import 'package:chess/features/game/match_store.dart';
import 'package:chess/features/progress/progress.dart';
import 'package:chess/features/progress/progress_provider.dart';
import 'package:chess/features/reminders/reminder_plan.dart';
import 'package:chess/l10n/l10n.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Перепланировать напоминания: при запуске и при каждом уходе в фон, когда
/// прогресс уже сохранён. Выключены в настройках — всё снимаем.
Future<void> rescheduleReminders(ProviderContainer c) => _reschedule(
      notifications: c.read(localNotificationsProvider),
      settings: c.read(coreSettingsProvider),
      progress: c.read(progressProvider),
      unfinished: c.read(matchStoreProvider).load() != null ||
          c.read(tournamentMatchStoreProvider).load() != null,
    );

/// Перепланирования идут строго по очереди: иначе «выключить» могло бы
/// выполниться посреди «запланировать» и оставить напоминания включёнными.
Future<void> _queue = Future<void>.value();

Future<void> _reschedule({
  required LocalNotifications notifications,
  required CoreSettings settings,
  required Progress progress,
  required bool unfinished,
}) {
  final next = _queue.then((_) => _rescheduleNow(
        notifications: notifications,
        settings: settings,
        progress: progress,
        unfinished: unfinished,
      ).catchError((Object e, StackTrace s) {
        FlutterError.reportError(FlutterErrorDetails(exception: e, stack: s, library: 'chess/reminders'));
      }));
  _queue = next;
  return next;
}

Future<void> _rescheduleNow({
  required LocalNotifications notifications,
  required CoreSettings settings,
  required Progress progress,
  required bool unfinished,
}) async {
  if (!settings.notifications) {
    await notifications.cancelAll();
    return;
  }
  final locale = resolveAppLocale(settings.locale, PlatformDispatcher.instance.locales);
  await notifications.replaceAll(planReminders(
    progress: progress,
    now: DateTime.now(),
    hasUnfinishedGame: unfinished,
    l: lookupAppLocalizations(locale),
  ));
}

/// Для вызова из виджетов и провайдеров: `ref.read(remindersProvider)()`.
final remindersProvider = Provider<Future<void> Function()>(
  (ref) => () => _reschedule(
        notifications: ref.read(localNotificationsProvider),
        settings: ref.read(coreSettingsProvider),
        progress: ref.read(progressProvider),
        unfinished: ref.read(matchStoreProvider).load() != null ||
            ref.read(tournamentMatchStoreProvider).load() != null,
      ),
);

/// Попросить разрешение на уведомления один раз — в момент, когда напоминание
/// явно полезно (забрали первую награду дня). Дальше — только из настроек.
Future<void> askRemindersOnce(ProviderContainer ref) async {
  const key = 'notif.asked';
  final kv = ref.read(kvStoreProvider);
  if (kv.get<bool>(key) ?? false) return;
  if (!ref.read(coreSettingsProvider).notifications) return;
  try {
    await ref.read(localNotificationsProvider).requestPermission();
  } catch (e, s) {
    FlutterError.reportError(FlutterErrorDetails(exception: e, stack: s, library: 'chess/reminders'));
    return;
  }
  // Флаг — после запроса: если запрос упал, спросим в другой раз.
  await kv.put(key, true);
  await ref.read(remindersProvider)();
}
