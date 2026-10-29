import 'package:chess/app/theme.dart';
import 'package:chess/features/board/board_theme.dart';
import 'package:chess/features/progress/progress_provider.dart';
import 'package:chess/features/progress/styles_catalog.dart';
import 'package:chess/features/reminders/reminders.dart';
import 'package:chess/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Награда дня: семь дней подряд, на седьмой — редкий предмет коллекции.
Future<void> showDailyReward(BuildContext context, WidgetRef ref) async {
  // Диалог ждёт игрока сколько угодно: за это время экран меню может
  // смениться (поворот, широкое окно) — дальше работаем через контейнер.
  final container = ProviderScope.containerOf(context, listen: false);
  final p = ref.read(progressProvider);
  final d = p.daily(DateTime.now());
  if (!d.available) return;
  final t = BoardThemeScope.of(context);
  final l = context.l10n;
  final rare = nextRewardItem(ref.read(ownedItemsProvider), UnlockKind.daily);
  final rareName = rare == null ? null : collectionItemName(rare.id, ref.read(themesProvider), context.lang);
  final claim = await showDialog<bool>(
      useRootNavigator: false,
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l.dailyTitle, style: display(20, color: t.text)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 1; i <= 7; i++)
                _Day(
                  day: i,
                  done: i < d.day,
                  today: i == d.day,
                  rare: i == 7 && rare != null,
                  label: '${kDailyHints[i - 1]}',
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            d.day == 7 && rareName != null
                ? l.dailyRare(rareName)
                : l.dailyHints(d.day, kDailyHints[d.day - 1]),
            textAlign: TextAlign.center,
            style: body(15, weight: 700, color: t.text),
          ),
          const SizedBox(height: 6),
          Text(
            l.dailyNote,
            textAlign: TextAlign.center,
            style: body(13, color: t.textMuted),
          ),
        ],
      ),
      actions: [
        FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(l.dailyClaim)),
      ],
    ),
  );
  if (claim != true) return;
  container.read(progressProvider.notifier).claimDaily();
  // Серия началась — теперь напоминание о завтрашней награде имеет смысл.
  await askRemindersOnce(container);
}

class _Day extends StatelessWidget {
  const _Day({
    required this.day,
    required this.done,
    required this.today,
    required this.label,
    this.rare = false,
  });

  final int day;
  final bool done;
  final bool today;
  final String label;

  /// Седьмой день с редким предметом — подарок вместо числа.
  final bool rare;

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    return Container(
      width: 30,
      constraints: const BoxConstraints(minHeight: 42),
      decoration: BoxDecoration(
        color: today ? t.accentText : (done ? t.accentText.withValues(alpha: 0.3) : t.surface),
        borderRadius: BorderRadius.circular(8),
      ),
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('$day', style: body(10, weight: 600, color: today ? t.onButton : t.textMuted)),
          if (rare)
            Icon(Icons.card_giftcard_rounded, size: 16, color: today ? t.onButton : t.accentText)
          else
            Text(label, style: body(13, weight: 800, color: today ? t.onButton : t.text)),
        ],
      ),
    );
  }
}
