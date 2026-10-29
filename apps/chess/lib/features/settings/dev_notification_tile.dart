import 'dart:async';

import 'package:chess/app/widgets.dart';
import 'package:chess/core/notifications/local_notifications.dart';
import 'package:chess/features/events/seasonal_events.dart';
import 'package:chess/features/game/rate_prompt.dart';
import 'package:chess/features/progress/progress.dart';
import 'package:chess/features/progress/progress_provider.dart';
import 'package:chess/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Дев-инструмент: показать любое из напоминаний через 5 секунд — успеть
/// свернуть приложение или заблокировать экран и посмотреть, как оно выглядит.
/// Тексты, канал и иконка — те же, что у настоящих напоминаний.
class DevNotificationTile extends ConsumerWidget {
  const DevNotificationTile({super.key});

  /// Отдельный id: не заменяет настоящие запланированные напоминания.
  static const _id = 99;
  static const _delay = Duration(seconds: 5);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListTile(
      leading: const Icon(Icons.bug_report_outlined),
      title: const Text('DEV: показать напоминание'),
      subtitle: const Text('Через 5 секунд — можно свернуть приложение'),
      onTap: () => _pick(context, ref),
    );
  }

  Future<void> _pick(BuildContext context, WidgetRef ref) async {
    final l = context.l10n;
    final options = <(String, String, String)>[
      ('Награда дня', l.remindDailyTitle, l.remindDailyBody(3)),
      (
        'Турнир недели',
        l.remindTournamentTitle,
        l.remindTournamentBody(Tournament.winsNeeded - 1, Tournament.games - 2),
      ),
      ('Незаконченная партия', l.remindUnfinishedTitle, l.remindUnfinishedBody),
      ('Давно не играли', l.remindComebackTitle, l.remindComebackBody),
    ];
    final picked = await showAdaptiveSheet<(String, String, String)>(
      context: context,
      builder: (context, _) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final o in options)
              ListTile(title: Text(o.$1), subtitle: Text(o.$2), onTap: () => Navigator.pop(context, o)),
          ],
        ),
      ),
    );
    if (picked == null || !context.mounted) return;
    final notifications = ref.read(localNotificationsProvider);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final allowed = await notifications.requestPermission();
    if (!allowed) {
      messenger?.showSnackBar(const SnackBar(content: Text('Уведомления запрещены в настройках системы')));
      return;
    }
    messenger?.showSnackBar(const SnackBar(content: Text('Напоминание придёт через 5 секунд')));
    // Ждём, а не планируем: неточное расписание Android может отложить его на
    // минуты. Уход в фон перепланирует настоящие напоминания и снимает показанные,
    // поэтому показываем уже после него.
    await Future<void>.delayed(_delay);
    await notifications.showNow(PlannedNotification(id: _id, at: DateTime.now(), title: picked.$2, body: picked.$3));
  }
}

/// Дев-инструмент: включить ивент вне его дат или выключить идущий.
class DevEventTile extends ConsumerWidget {
  const DevEventTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dev = ref.watch(devSeasonProvider);
    return ListTile(
      leading: const Icon(Icons.bug_report_outlined),
      title: const Text('DEV: ивент'),
      subtitle: Text(_label(dev)),
      onTap: () async {
        final options = <String?>[null, '', for (final e in kEvents) e.id];
        final picked = await showAdaptiveSheet<(String?,)>(
          context: context,
          builder: (context, _) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final o in options)
                  ListTile(
                    title: Text(_label(o)),
                    trailing: o == dev ? const Icon(Icons.check_rounded) : null,
                    onTap: () => Navigator.pop(context, (o,)),
                  ),
              ],
            ),
          ),
        );
        if (picked != null) ref.read(devSeasonProvider.notifier).set(picked.$1);
      },
    );
  }

  static String _label(String? id) => switch (id) {
    null => 'По календарю',
    '' => 'Выключен',
    _ => '${eventById(id)?.title.ru ?? id} — неделя с сегодня',
  };
}

/// Дев-инструмент: окно «Нравится игра?», как после победы. Ответ не
/// запоминается — настоящая просьба об оценке придёт как обычно.
class DevRateTile extends ConsumerWidget {
  const DevRateTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListTile(
      leading: const Icon(Icons.bug_report_outlined),
      title: const Text('DEV: окно «Оценить приложение»'),
      onTap: () => askRate(context, ref, record: false),
    );
  }
}
