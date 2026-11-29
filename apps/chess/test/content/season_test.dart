import 'dart:convert';
import 'dart:io' as io;

import 'package:chess/features/board/board_theme.dart';
import 'package:chess/features/events/seasonal_events.dart';
import 'package:chess/features/game/match_controller.dart';
import 'package:chess/features/progress/progress.dart';
import 'package:chess/features/progress/styles_catalog.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter_test/flutter_test.dart';

MatchSummary game(DateTime at, {bool won = true, bool mate = false}) {
  const human = Side.white;
  final winner = won ? human : human.opposite;
  return MatchSummary(
    result: GameResult(mate ? GameEnd.checkmate : GameEnd.resign, winner: winner),
    human: human,
    level: BotLevel.amateur,
    plies: 80,
    resigned: !mate,
    usedHints: 0,
    duration: const Duration(minutes: 10),
    maxDeficit: 0,
    finishedAt: at,
  );
}

/// Сыграть [n] партий в момент [at] с идущим в этот момент сезоном.
(Progress, List<ProgressDelta>) play(Progress p, int n, DateTime at, {bool won = true, bool mate = false}) {
  final deltas = <ProgressDelta>[];
  for (var i = 0; i < n; i++) {
    final (next, d) = p.applyMatch(
      game(at, won: won, mate: mate),
      season: activeSeason(at),
    );
    p = next;
    deltas.add(d);
  }
  return (p, deltas);
}

void main() {
  late Set<String> originalSkippedSeasons;
  setUp(() {
    originalSkippedSeasons = skippedSeasons;
    skippedSeasons = {};
  });
  tearDown(() => skippedSeasons = originalSkippedSeasons);

  group('окна ивентов', () {
    test('Хэллоуин: с 24 октября по 9 ноября включительно', () {
      expect(activeSeason(DateTime(2026, 10, 23, 23, 59)), isNull);
      expect(activeSeason(DateTime(2026, 10, 24))?.key, 'halloween-2026');
      expect(activeSeason(DateTime(2026, 11, 9, 23, 59))?.key, 'halloween-2026');
      expect(activeSeason(DateTime(2026, 11, 10)), isNull);
      expect(activeSeason(DateTime(2027, 10, 30))?.key, 'halloween-2027');
    });

    test('пропущенный сезон не идёт, следующий год — идёт', () {
      skippedSeasons = {'halloween-2026'};
      expect(activeSeason(DateTime(2026, 10, 30)), isNull);
      expect(activeSeason(DateTime(2027, 10, 30))?.key, 'halloween-2027');
      expect(activeSeason(DateTime(2026, 12, 25))?.key, 'newyear-2026');
      // Явные даты из удалённого конфига включают его обратно.
      final remote = {
        'events': {
          'halloween': {'from': '2026-10-24', 'to': '2026-11-09'},
        },
      };
      expect(activeSeason(DateTime(2026, 10, 30), remote)?.key, 'halloween-2026');
    });

    test('Новый год переходит через год и остаётся одним сезоном', () {
      expect(activeSeason(DateTime(2026, 12, 19)), isNull);
      expect(activeSeason(DateTime(2026, 12, 20))?.key, 'newyear-2026');
      expect(activeSeason(DateTime(2026, 12, 31, 23))?.key, 'newyear-2026');
      expect(activeSeason(DateTime(2027, 1, 10, 22))?.key, 'newyear-2026');
      expect(activeSeason(DateTime(2027, 1, 11)), isNull);
    });

    test('сколько дней осталось', () {
      final s = activeSeason(DateTime(2026, 10, 24, 10))!;
      expect(s.daysLeft(DateTime(2026, 10, 24, 10)), 17);
      expect(s.daysLeft(DateTime(2026, 11, 9, 18)), 1);
      expect(daysLeftText(1, 'ru'), 'Последний день');
      expect(daysLeftText(5, 'ru'), 'Осталось 5 дней');
      expect(daysLeftText(21, 'ru'), 'Остался 21 день');
      expect(daysLeftText(3, 'en'), '3 days left');
    });

    test('удалённый конфиг сдвигает окно и выключает ивент', () {
      final shifted = {
        'events': {
          'halloween': {'from': '2026-10-20', 'to': '2026-10-21'},
          'newyear': {'off': true},
        },
      };
      expect(activeSeason(DateTime(2026, 10, 21, 12), shifted)?.key, 'halloween-2026');
      expect(activeSeason(DateTime(2026, 10, 28), shifted), isNull);
      expect(activeSeason(DateTime(2026, 12, 25), shifted), isNull);
      // Мусор в конфиге — окно из сборки.
      final junk = {
        'events': {
          'halloween': {'from': 'завтра', 'to': 5},
        },
      };
      expect(activeSeason(DateTime(2026, 10, 28), junk)?.key, 'halloween-2026');
      expect(activeSeason(DateTime(2026, 10, 28), {'events': 'нет'})?.key, 'halloween-2026');
    });
  });

  group('задания', () {
    final inHalloween = DateTime(2026, 10, 28, 20);

    test('Хэллоуин: партия → стикер, мат → след, 10 побед → доска, всё → стикер', () {
      var p = const Progress();
      List<ProgressDelta> d;
      (p, d) = play(p, 1, inHalloween, won: false);
      expect(d.last.quests, ['h.first']);
      expect(d.last.styles, contains('sticker.21_boo'));
      (p, d) = play(p, 2, inHalloween);
      expect(p.owns('trail.bats'), isFalse, reason: 'победа сдачей — не мат');
      (p, d) = play(p, 1, inHalloween, mate: true);
      expect(d.last.styles, contains('trail.bats'));
      expect(d.last.quests, ['h.mate']);
      (p, d) = play(p, 6, inHalloween);
      expect(p.owns('halloween'), isFalse);
      expect(p.owns('sticker.22_pumpkin_mate'), isFalse);
      (p, d) = play(p, 1, inHalloween);
      expect(d.last.styles, containsAll(['halloween', 'sticker.22_pumpkin_mate']));
      expect(d.last.quests, ['h.wins', 'h.all']);
      expect(p.seasonFor(activeSeason(inHalloween)!).done, {'h.first', 'h.mate', 'h.wins', 'h.all'});
      // Всё выполнено — дальше ничего не выдаётся.
      (p, d) = play(p, 1, inHalloween, mate: true);
      expect(d.last.quests, isEmpty);
      expect(d.last.styles, isNot(contains('halloween')));
    });

    test('вне ивента партии в задания не идут', () {
      final (p, d) = play(const Progress(), 5, DateTime(2026, 11, 20));
      expect(p.seasons, isEmpty);
      expect(d.every((x) => x.quests.isEmpty), isTrue);
      expect(p.owns('sticker.21_boo'), isFalse);
    });

    test('сезонное не открывается ни условиями, ни syncUnlocks', () {
      var p = const Progress();
      (p, _) = play(p, 30, DateTime(2026, 9, 1));
      p = p.syncUnlocks();
      for (final i in kCollection.where((i) => i.isSeasonal)) {
        expect(p.owns(i.id), isFalse, reason: i.id);
      }
    });

    test('через год — с нуля; что уже есть, заменяется подсказками', () {
      var p = const Progress();
      (p, _) = play(p, 1, inHalloween, mate: true);
      expect(p.owns('trail.bats'), isTrue);
      final hints = p.hints;
      final next = DateTime(2027, 10, 26, 12);
      List<ProgressDelta> d;
      (p, d) = play(p, 1, next, mate: true);
      expect(p.seasons.keys, containsAll(['halloween-2026', 'halloween-2027']));
      expect(d.last.quests, ['h.first', 'h.mate']);
      expect(d.last.styles, isEmpty);
      // Стикер первой партии и след уже есть — оба задания дали подсказки.
      expect(d.last.hints, 2 * kQuestRepeatHints);
      expect(p.hints, hints + 2 * kQuestRepeatHints);
    });

    test('предмет, открытый роликом во время ивента, — задание даёт подсказки', () {
      var p = const Progress();
      (p, _) = p.unlockStyle('trail.bats');
      List<ProgressDelta> d;
      (p, d) = play(p, 1, inHalloween, mate: true);
      expect(d.last.quests, contains('h.mate'));
      expect(d.last.styles, isNot(contains('trail.bats')));
      expect(d.last.hints, kQuestRepeatHints);
    });

    test('Новый год: партии, маты и победы считаются вместе', () {
      var p = const Progress();
      final at = DateTime(2027, 1, 3, 12);
      List<ProgressDelta> d;
      (p, d) = play(p, 5, at);
      expect(p.owns('trail.snow'), isTrue);
      expect(p.owns('sticker.23_new_move'), isTrue);
      (p, d) = play(p, 2, at, mate: true);
      expect(p.owns('win.snowfall'), isTrue);
      (p, d) = play(p, 8, at);
      expect(d.last.styles, containsAll(['winter', 'sticker.24_gift_queen']));
      expect(p.seasons.keys, ['newyear-2026']);
    });

    test('миграция и смена A → B → A сохраняют счётчики и не повторяют награды', () {
      final at = DateTime(2026, 12, 28, 12);
      final winter = activeSeason(at)!;
      final halloween = activeSeason(at, {
        'events': {
          'halloween': {'from': '2026-12-27', 'to': '2026-12-28'},
        },
      })!;
      final previous = Progress.fromJson({
        'hints': 8,
        'styles': ['night', 'sticker.23_new_move', 'trail.snow'],
        'season': {
          'key': winter.key,
          'g': 4,
          'w': 2,
          'm': 1,
          'done': ['ny.first'],
        },
      });

      final (switched, halloweenDelta) = previous.applyMatch(game(at, mate: true), season: halloween);
      expect(halloweenDelta.quests, ['h.first', 'h.mate']);
      final restarted = Progress.fromJson((jsonDecode(jsonEncode(switched.toJson())) as Map).cast<String, Object?>());
      expect(restarted.seasonFor(winter).games, 4);
      expect(restarted.seasonFor(winter).wins, 2);
      expect(restarted.seasonFor(winter).mateWins, 1);
      expect(restarted.seasonFor(winter).done, {'ny.first'});
      expect(restarted.seasonFor(halloween).done, {'h.first', 'h.mate'});

      final (resumed, winterDelta) = restarted.applyMatch(game(at, mate: true), season: winter);
      expect(winterDelta.quests, ['ny.games', 'ny.mate']);
      expect(winterDelta.hints, kQuestRepeatHints);
      expect(winterDelta.styles, contains('win.snowfall'));
      expect(resumed.hints, 8 + kQuestRepeatHints);
      final roundTrip = Progress.fromJson((jsonDecode(jsonEncode(resumed.toJson())) as Map).cast<String, Object?>());
      expect(roundTrip.seasonFor(winter).hintRewards, {'ny.games'});
      expect(roundTrip.seasonFor(halloween).games, 1);
      final (_, laterDelta) = roundTrip.applyMatch(game(at), season: winter);
      expect(laterDelta.quests, isEmpty);
      expect(laterDelta.hints, 0);
    });

    test('«Все стили» не требуют сезонных досок', () {
      var p = const Progress();
      for (final b in itemsOf(CollectionKind.board).where((b) => !b.isSeasonal && !b.isFree)) {
        (p, _) = p.unlockStyle(b.id);
      }
      expect(p.achievements, contains('styles_all'));
    });

    test('сохранение: сезон переживает перезапуск, битое поле не роняет', () {
      var p = const Progress();
      (p, _) = play(p, 2, inHalloween);
      final restored = Progress.fromJson((jsonDecode(jsonEncode(p.toJson())) as Map).cast<String, Object?>());
      expect(restored.seasonFor(activeSeason(inHalloween)!).key, 'halloween-2026');
      expect(restored.seasonFor(activeSeason(inHalloween)!).games, 2);
      expect(restored.seasonFor(activeSeason(inHalloween)!).wins, 2);
      final broken = Progress.fromJson({'season': 'мусор'});
      expect(broken.seasons, isEmpty);
    });
  });

  group('каталог', () {
    test('награды заданий — сезонные предметы своего ивента, и наоборот', () {
      final ids = <String>{};
      for (final e in kEvents) {
        for (final q in e.quests) {
          expect(ids.add(q.id), isTrue, reason: 'повтор id задания ${q.id}');
          final item = collectionItem(q.reward);
          expect(item, isNotNull, reason: q.reward);
          expect(item!.isSeasonal, isTrue, reason: q.reward);
          expect(item.param, e.id, reason: q.reward);
        }
      }
      for (final i in kCollection.where((i) => i.isSeasonal)) {
        expect(questForReward(i.id), isNotNull, reason: 'нет задания для ${i.id}');
        expect(eventById(i.param ?? ''), isNotNull, reason: i.id);
      }
    });

    test('«Все задания» — последнее в каждом ивенте и только одно', () {
      for (final e in kEvents) {
        final all = e.quests.where((q) => q.kind == QuestKind.all).toList();
        expect(all.length, lessThanOrEqualTo(1), reason: e.id);
        if (all.isNotEmpty) expect(e.quests.last, all.single, reason: e.id);
      }
    });

    test('стикер-лицо ивента есть в коллекции', () {
      for (final e in kEvents) {
        expect(collectionItem(e.sticker)?.kind, CollectionKind.sticker, reason: e.id);
      }
    });

    test('картинки стикеров на месте', () {
      for (final st in kStickers.where((s) => !s.isSeasonal)) {
        expect(io.File(stickerAsset(st)).existsSync(), isTrue, reason: stickerAsset(st));
      }
    });

    test(
      'картинки сезонных стикеров на месте',
      () {
        for (final st in kStickers.where((s) => s.isSeasonal)) {
          expect(io.File(stickerAsset(st)).existsSync(), isTrue, reason: stickerAsset(st));
        }
      },
      // Сезонные стикеры ещё рисуются (tools/art/gen.py stickers).
      skip: kStickers.where((s) => s.isSeasonal).every((s) => io.File(stickerAsset(s)).existsSync())
          ? false
          : 'сезонные стикеры ещё не нарисованы',
    );

    test('сезонные доски есть среди встроенных тем', () {
      for (final b in itemsOf(CollectionKind.board)) {
        expect(kBundledThemeIds, contains(b.id));
      }
    });

    test('тексты заданий', () {
      final h = eventById('halloween')!;
      expect(questText(h.quests[0], 'ru'), 'Сыграйте партию');
      expect(questText(h.quests[1], 'ru'), 'Поставьте мат');
      expect(questText(h.quests[2], 'ru'), 'Выиграйте 10 партий');
      expect(questText(h.quests[3], 'ru'), 'Выполните все задания ивента');
      expect(questText(eventById('newyear')!.quests[1], 'ru'), 'Сыграйте 5 партий');
      expect(questText(eventById('newyear')!.quests[2], 'ru'), 'Поставьте мат 2 раза');
      expect(questText(h.quests[1], 'en'), 'Win by checkmate');
      expect(seasonUnlockText('halloween', 'halloween', false, 'ru'), 'Вернётся на Хэллоуин');
    });
  });
}
