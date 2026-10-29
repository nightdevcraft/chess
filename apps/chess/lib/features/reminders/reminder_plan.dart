import 'package:chess/core/notifications/local_notifications.dart';
import 'package:chess/features/progress/progress.dart';
import 'package:chess/l10n/l10n.dart';

/// Когда напоминать: вечером, когда обычно есть минутка на партию.
const int kReminderHour = 19;

/// Через сколько дней тишины позвать обратно.
const int kComebackDays = 3;

abstract final class ReminderId {
  static const int daily = 1;
  static const int tournament = 2;
  static const int comeback = 3;
}

/// Что напомнить, исходя из прогресса. Правила:
/// * серия наград дня — вечером следующего дня, чтобы неделя не сгорела;
/// * турнир недели начат, но не окончен — в воскресенье, последний шанс;
/// * три дня без игры — один раз позвать обратно.
/// Не больше одного напоминания в день; если дни совпали, важнее турнир,
/// потом награда дня.
List<PlannedNotification> planReminders({
  required Progress progress,
  required DateTime now,
  required bool hasUnfinishedGame,
  required AppLocalizations l,
}) {
  final today = DateTime(now.year, now.month, now.day);
  DateTime at(DateTime day, [int hour = kReminderHour]) => DateTime(day.year, day.month, day.day, hour);
  final out = <PlannedNotification>[];
  final usedDays = <DateTime>{};
  bool free(DateTime t) => t.isAfter(now) && !usedDays.contains(DateTime(t.year, t.month, t.day));
  void add(int id, DateTime t, String title, String body) {
    usedDays.add(DateTime(t.year, t.month, t.day));
    out.add(PlannedNotification(id: id, at: t, title: title, body: body));
  }

  // Турнир: воскресенье текущей недели, 18:00.
  final tt = progress.tournament;
  if (tt != null && tt.week == weekId(now) && tt.played > 0 && !tt.finished) {
    final monday = today.subtract(Duration(days: now.weekday - 1));
    final sunday = at(monday.add(const Duration(days: 6)), kReminderHour - 1);
    if (free(sunday)) {
      add(
        ReminderId.tournament,
        sunday,
        l.remindTournamentTitle,
        l.remindTournamentBody(Tournament.winsNeeded - tt.wins, Tournament.games - tt.played),
      );
    }
  }

  // Награда дня: серия идёт — напомнить в день следующей награды.
  final d = progress.daily(now);
  if (progress.dailyStreak > 0 && progress.dailyStreak < 7) {
    final claimedToday = !d.available;
    final day = claimedToday ? today.add(const Duration(days: 1)) : today;
    final next = claimedToday ? progress.dailyStreak + 1 : d.day;
    // Если сегодня ещё не забрана, а серия прервалась, day == 1 — напоминать
    // нечего: неделя уже начнётся заново.
    if (next > 1) {
      final t = at(day);
      if (free(t)) add(ReminderId.daily, t, l.remindDailyTitle, l.remindDailyBody(next));
    }
  }

  // Позвать обратно после нескольких дней тишины.
  var back = at(today.add(const Duration(days: kComebackDays)));
  while (!free(back)) {
    back = back.add(const Duration(days: 1));
  }
  add(
    ReminderId.comeback,
    back,
    hasUnfinishedGame ? l.remindUnfinishedTitle : l.remindComebackTitle,
    hasUnfinishedGame ? l.remindUnfinishedBody : l.remindComebackBody,
  );
  return out;
}
