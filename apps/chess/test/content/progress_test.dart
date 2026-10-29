import 'dart:convert';

import 'package:chess/features/game/match_controller.dart';
import 'package:chess/features/progress/progress.dart';
import 'package:chess/features/progress/styles_catalog.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter_test/flutter_test.dart';

MatchSummary summary({
  bool won = true,
  BotLevel level = BotLevel.amateur,
  bool mars = false,
  int turns = 100,
  int hints = 0,
  Side human = Side.white,
  int deficit = 0,
}) {
  final winner = won ? human : human.opposite;
  return MatchSummary(
    result: GameResult(mars ? GameEnd.checkmate : GameEnd.resign, winner: winner),
    human: human,
    level: level,
    plies: turns * 2,
    resigned: false,
    usedHints: hints,
    duration: const Duration(minutes: 10),
    maxDeficit: deficit,
    finishedAt: DateTime(2026, 9, 29, 15),
  );
}

void main() {
  test('первая победа, марс, серия и стили', () {
    var p = const Progress();
    ProgressDelta d;
    (p, d) = p.applyMatch(summary(mars: true));
    expect(d.achievements, containsAll(['first_win', 'first_mars', 'beat_amateur']));
    expect(p.streak, 1);
    (p, d) = p.applyMatch(summary());
    (p, d) = p.applyMatch(summary());
    expect(d.achievements, contains('streak_3'));
    expect(p.styles, containsAll(['night', 'tiles', 'marble']));
    expect(d.styles, containsAll(['tiles', 'marble']));
    expect(p.achievements, contains('styles_3'));
    (p, d) = p.applyMatch(summary(won: false));
    expect(p.streak, 0);
    expect(p.bestStreak, 3);
    expect(p.stats(BotLevel.amateur).played, 4);
    expect(p.stats(BotLevel.amateur).losses, 1);
  });

  test('рейтинг растёт от побед над Мастером сильнее', () {
    final base = const Progress();
    final (a, _) = base.applyMatch(summary(level: BotLevel.novice));
    final (b, _) = base.applyMatch(summary(level: BotLevel.master));
    expect(b.rating - base.rating, greaterThan(a.rating - base.rating));
  });

  test('награда дня: серия, сброс и редкий стиль на седьмой день', () {
    var p = const Progress();
    final day0 = DateTime(2026, 9, 1, 10);
    for (var i = 0; i < 7; i++) {
      final (np, d) = p.claimDaily(day0.add(Duration(days: i)));
      p = np;
      if (i < 6) expect(d.hints, greaterThan(0));
    }
    expect(p.styles, contains('ice'));
    expect(p.achievements, contains('daily_7'));
    expect(p.daily(day0.add(const Duration(days: 6))).available, isFalse);
    // Пропуск дня — неделя заново.
    expect(p.daily(day0.add(const Duration(days: 9))).day, 1);
  });

  test('турнир: три победы из пяти — приз', () {
    var p = const Progress();
    for (var i = 0; i < 3; i++) {
      (p, _) = p.applyMatch(summary(level: BotLevel.master), inTournament: true);
    }
    expect(p.tournament!.won, isTrue);
    final (claimed, d) = p.claimTournament();
    expect(d.styles, contains('amber'));
    expect(claimed.achievements, contains('tournament'));
    final (again, d2) = claimed.claimTournament();
    expect(d2.isEmpty, isTrue);
    expect(again.styles, contains('amber'));
  });

  test('награда дня: часы назад после награды «из будущего» — ничего', () {
    var p = const Progress();
    (p, _) = p.claimDaily(DateTime(2026, 9, 10, 10));
    expect(p.daily(DateTime(2026, 9, 5, 10)).available, isFalse);
    expect(p.daily(DateTime(2026, 9, 11, 10)).available, isTrue);
  });

  test('турнир: партия прошлой недели в новый турнир не идёт', () {
    final s = MatchSummary(
      result: const GameResult(GameEnd.checkmate, winner: Side.white),
      human: Side.white,
      level: BotLevel.master,
      plies: 80,
      resigned: false,
      usedHints: 0,
      duration: const Duration(minutes: 30),
      startedAt: DateTime(2026, 9, 27, 23), // воскресенье
      finishedAt: DateTime(2026, 9, 28, 0, 20), // понедельник
    );
    final (p, _) = const Progress().applyMatch(s, inTournament: true);
    expect(p.tournament?.played ?? 0, 0);
  });

  test('турнир «из будущего» закрывает текущую неделю', () {
    final t = Tournament.fromJson({'week': '2026-10-05', 'played': 1}, '2026-09-28');
    expect(t.week, '2026-09-28');
    expect(t.finished, isTrue);
  });

  test('сохранение и загрузка', () {
    var p = const Progress();
    (p, _) = p.applyMatch(summary(mars: true, level: BotLevel.master));
    (p, _) = p.solvePuzzle('p001');
    final back = Progress.fromJson(p.toJson(), now: DateTime(2026, 9, 29));
    expect(back.toJson(), p.toJson());
  });

  test('камбэк и секретные достижения', () {
    final (p, d) = const Progress().applyMatch(summary(deficit: 45, human: Side.black));
    expect(d.achievements, containsAll(['comeback', 'second_hand']));
    expect(p.achievements, isNot(contains('night_owl')));
  });

  test('коллекция: стартовые предметы открыты, прогресс к условию', () {
    const p = Progress();
    for (final id in ['night', 'pieces.classic', 'trail.none', 'win.fall']) {
      expect(p.owns(id), isTrue, reason: id);
    }
    expect(p.owns('pieces.elves'), isFalse);
    expect(p.progressToward(collectionItem('tiles')!), (0, 3));
    expect(p.progressToward(collectionItem('walnut')!), isNull);
  });

  test('коллекция: партии и победы открывают доски', () {
    var p = const Progress();
    ProgressDelta d;
    final opened = <String>[];
    for (var i = 0; i < 12; i++) {
      (p, d) = p.applyMatch(summary());
      opened.addAll(d.styles);
      if (i == 4) expect(p.owns('sakura'), isTrue, reason: '5 партий');
    }
    expect(opened, containsAll(['sakura', 'malachite']));
    expect(p.owns('malachite'), isTrue, reason: '12 побед');
  });

  test('коллекция: награды дня и турнира идут по порядку', () {
    var p = const Progress();
    final day0 = DateTime(2026, 9, 1, 10);
    final rare = <String>[];
    for (var i = 0; i < 28; i++) {
      final (np, d) = p.claimDaily(day0.add(Duration(days: i)));
      p = np;
      rare.addAll(d.styles.where((s) => collectionItem(s)?.unlock == UnlockKind.daily));
    }
    expect(rare, ['ice', 'trail.ink']);

    for (var week = 0; week < 3; week++) {
      final start = DateTime(2026, 10, 5 + week * 7, 12);
      for (var i = 0; i < 3; i++) {
        (p, _) = p.applyMatch(summary(level: BotLevel.master), inTournament: true, now: start);
      }
      final (np, d) = p.claimTournament();
      p = np;
      if (week == 0) expect(d.styles, contains('amber'));
      if (week == 1) expect(d.styles, contains('win.fireworks'));
      if (week == 2) expect(d.hints, 5);
    }
  });

  test('коллекция: старый прогресс получает заслуженное при загрузке', () {
    var p = const Progress();
    for (var i = 0; i < 5; i++) {
      (p, _) = p.applyMatch(summary());
    }
    final json = jsonDecode(jsonEncode(p.toJson())) as Map<String, Object?>;
    json['styles'] = (json['styles']! as List).where((s) => s != 'sakura').toList();
    final old = Progress.fromJson(json);
    expect(old.owns('sakura'), isFalse);
    expect(old.syncUnlocks().owns('sakura'), isTrue);
  });

  test('стикеры: события и достижения', () {
    var p = const Progress();
    ProgressDelta d;
    expect(p.owns('sticker.01_hi'), isTrue);
    (p, d) = p.useHint();
    expect(d.styles, contains('sticker.04_thinking'));
    (p, d) = p.applyMatch(summary(won: false));
    expect(d.styles, contains('sticker.16_oh_well'));
    (p, d) = p.applyMatch(summary(mars: true));
    expect(d.styles, containsAll(['sticker.08_rematch', 'sticker.03_mate']));
    (p, d) = p.markEvent(ProgressEvent.duo);
    expect(d.styles, ['sticker.05_your_move']);
    (p, d) = p.markEvent(ProgressEvent.duo);
    expect(d.isEmpty, isTrue);
    final back = Progress.fromJson(p.toJson());
    expect(back.events, p.events);
  });
}
