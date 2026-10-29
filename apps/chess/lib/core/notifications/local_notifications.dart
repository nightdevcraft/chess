import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
// Пояса только с 10-летней историей: полной базе незачем быть в APK —
// напоминания планируются максимум на несколько дней вперёд.
import 'package:timezone/data/latest_10y.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Одно запланированное напоминание.
@immutable
final class PlannedNotification {
  const PlannedNotification({required this.id, required this.at, required this.title, required this.body});

  final int id;
  final DateTime at;
  final String title;
  final String body;

  @override
  String toString() => '#$id $at «$title»';
}

/// Локальные уведомления: ни сервера, ни токенов. Приложение само решает,
/// что и когда напомнить, и перепланирует всё при каждом уходе в фон.
abstract interface class LocalNotifications {
  Future<void> init();

  /// Спросить разрешение у системы. `false` — отказали или нечем показать.
  Future<bool> requestPermission();

  /// Заменить все запланированные напоминания этим списком.
  Future<void> replaceAll(List<PlannedNotification> list);

  Future<void> cancelAll();

  /// Дев-инструмент: показать напоминание сразу, как оно придёт по
  /// расписанию (тот же канал, иконка и важность). Расписание не трогает.
  Future<void> showNow(PlannedNotification n);
}

/// Для тестов и платформ без уведомлений.
final class NoNotifications implements LocalNotifications {
  const NoNotifications();

  @override
  Future<void> init() async {}

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<void> replaceAll(List<PlannedNotification> list) async {}

  @override
  Future<void> cancelAll() async {}

  @override
  Future<void> showNow(PlannedNotification n) async {}
}

final class PluginNotifications implements LocalNotifications {
  PluginNotifications({required this.channelName, required this.channelDescription});

  final String channelName;
  final String channelDescription;
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _ready;

  static const _channelId = 'reminders';

  @override
  Future<void> init() => _ready ??= _init().catchError((Object e) {
    // Не получилось (нет иконки, сбой плагина) — попробуем в следующий раз.
    _ready = null;
    throw e;
  });

  Future<void> _init() async {
    tzdata.initializeTimeZones();
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } catch (_) {
      // Неизвестная зона — остаёмся в UTC: напоминание сдвинется, но придёт.
    }
    const darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@drawable/ic_stat_knight'),
        iOS: darwin,
        macOS: darwin,
      ),
    );
  }

  @override
  Future<bool> requestPermission() async {
    await init();
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) return await android.requestNotificationsPermission() ?? false;
    final mac = _plugin.resolvePlatformSpecificImplementation<MacOSFlutterLocalNotificationsPlugin>();
    if (mac != null) return await mac.requestPermissions(alert: true, sound: true) ?? false;
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) return await ios.requestPermissions(alert: true, sound: true) ?? false;
    return false;
  }

  NotificationDetails get _details => NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      channelName,
      channelDescription: channelDescription,
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      // Белый конь в строке состояния, в шторке — янтарный кружок под ним.
      icon: '@drawable/ic_stat_knight',
      color: const Color(0xFFF2B35B),
    ),
    iOS: const DarwinNotificationDetails(),
    macOS: const DarwinNotificationDetails(),
  );

  @override
  Future<void> replaceAll(List<PlannedNotification> list) async {
    await init();
    await _plugin.cancelAll();
    final details = _details;
    final now = DateTime.now();
    for (final n in list) {
      if (!n.at.isAfter(now)) continue;
      await _plugin.zonedSchedule(
        id: n.id,
        title: n.title,
        body: n.body,
        scheduledDate: tz.TZDateTime.from(n.at, tz.local),
        notificationDetails: details,
        // Неточное время: напоминанию не нужна минута в минуту, а точные
        // будильники на Android 14 требуют отдельного разрешения.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  @override
  Future<void> cancelAll() async {
    await init();
    await _plugin.cancelAll();
  }

  @override
  Future<void> showNow(PlannedNotification n) async {
    await init();
    await _plugin.show(id: n.id, title: n.title, body: n.body, notificationDetails: _details);
  }
}

/// Переопределяется в `main`: в тестах уведомлений нет.
final localNotificationsProvider = Provider<LocalNotifications>((ref) => const NoNotifications());
