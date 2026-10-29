import 'dart:ui';

import 'package:chess/features/game/match_controller.dart';
import 'package:chess/features/progress/progress.dart';
import 'package:chess/features/reminders/reminder_plan.dart';
import 'package:chess/l10n/l10n.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final l = lookupAppLocalizations(const Locale('ru'));
  // Среда, 30 сентября 2026, 12:00.
  final now = DateTime(2026, 9, 30, 12);

  test('новый игрок: только «давно не играли» через три дня', () {
    final list = planReminders(progress: const Progress(), now: now, hasUnfinishedGame: false, l: l);
    expect(list.map((n) => n.id), [ReminderId.comeback]);
    expect(list.single.at, DateTime(2026, 10, 3, kReminderHour));
  });

  test('серия наград: напомнить завтра вечером', () {
    final (p, _) = const Progress().claimDaily(now);
    final list = planReminders(progress: p, now: now, hasUnfinishedGame: false, l: l);
    final daily = list.firstWhere((n) => n.id == ReminderId.daily);
    expect(daily.at, DateTime(2026, 10, 1, kReminderHour));
    expect(daily.body, contains('2'));
  });

  test('турнир начат — напомнить в воскресенье; не больше одного в день', () {
    var p = const Progress();
    (p, _) = p.applyMatch(_summary(), inTournament: true, now: now);
    final list = planReminders(progress: p, now: now, hasUnfinishedGame: true, l: l);
    final t = list.firstWhere((n) => n.id == ReminderId.tournament);
    expect(t.at.weekday, DateTime.sunday);
    final days = list.map((n) => DateTime(n.at.year, n.at.month, n.at.day)).toList();
    expect(days.toSet().length, days.length);
    expect(list.firstWhere((n) => n.id == ReminderId.comeback).title, l.remindUnfinishedTitle);
  });
}

MatchSummary _summary() => MatchSummary(
      result: const GameResult(GameEnd.checkmate, winner: Side.white),
      human: Side.white,
      level: BotLevel.master,
      plies: 90,
      resigned: false,
      usedHints: 0,
      duration: const Duration(minutes: 10),
      finishedAt: DateTime(2026, 9, 30, 12),
    );
