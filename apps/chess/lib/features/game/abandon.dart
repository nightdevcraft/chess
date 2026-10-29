import 'package:chess/core/analytics/analytics.dart';
import 'package:chess/features/game/game_screen.dart';
import 'package:chess/features/game/match_controller.dart';
import 'package:chess/features/game/match_store.dart';
import 'package:chess/features/progress/progress_provider.dart';
import 'package:chess/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Перед новой партией: если в том же сохранении есть незаконченная, игрок
/// подтверждает, что бросает её. Брошенная партия против компьютера
/// засчитывается как сдача — иначе из проигранной партии можно было бы уйти
/// без потери серии и рейтинга. Брошенная партия вдвоём просто удаляется.
///
/// `true` — можно начинать новую партию.
Future<bool> confirmAbandon(BuildContext context, WidgetRef ref, MatchStart start) async {
  if (start is! NewMatch) return true;
  final store = ref.read(
    start.duo ? duoMatchStoreProvider : (start.tournament ? tournamentMatchStoreProvider : matchStoreProvider),
  );
  final json = store.load();
  if (json == null) return true;
  final ok = await showDialog<bool>(
    useRootNavigator: false,
    context: context,
    builder: (context) {
      final l = context.l10n;
      return AlertDialog(
        title: Text(l.gameAbandonTitle),
        content: Text(start.duo ? l.gameAbandonDuoText : l.gameAbandonText),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l.gameAbandonCancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(l.gameAbandonConfirm)),
        ],
      );
    },
  );
  // Экран закрылся, пока был открыт диалог: ref его уже не читается.
  if (ok != true || !context.mounted) return false;
  if (!start.duo) await recordAbandoned(ref, json, inTournament: start.tournament);
  await store.clear();
  return true;
}

/// Записать брошенную партию как сдачу человека.
Future<void> recordAbandoned(WidgetRef ref, Map<String, Object?> json, {bool inTournament = false}) async {
  final c = MatchController.resume(
    json,
    wait: (_) async {},
    onFinished: (s) {
      ref
          .read(analyticsProvider)
          .send(
            AnalyticsEvent('game_end', {
              'level': s.level.name,
              'duo': 0,
              'result': 'loss',
              'plies': s.plies,
              'resigned': 1,
              'abandoned': 1,
              'hints': s.usedHints,
            }),
          );
      ref.read(progressProvider.notifier).recordMatch(s, inTournament: inTournament);
    },
  );
  final ctrl = c;
  if (ctrl == null) return;
  await ctrl.resign(loser: ctrl.human);
  ctrl.dispose();
}
