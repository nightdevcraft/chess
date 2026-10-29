import 'dart:convert';

import 'package:chess/features/game/match_controller.dart';
import 'package:chess/features/game/match_state.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

Square sq(String name) => Square.fromName(name);

/// Сохранение в памяти.
final class MemoryStore implements MatchStore {
  Map<String, Object?>? saved;
  int clears = 0;

  @override
  Future<void> save(Map<String, Object?> json) async => saved = jsonDecode(jsonEncode(json)) as Map<String, Object?>;

  @override
  Future<void> clear() async {
    saved = null;
    clears++;
  }
}

/// Бот по сценарию: ходы по очереди, дальше — запасной.
BotChooser scripted(List<String> moves) {
  var i = 0;
  return (game, level) async => i < moves.length ? game.parseUci(moves[i++])! : quickMove(game);
}

Future<void> settle() async {
  for (var i = 0; i < 30; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

MatchController newGame({
  Side human = Side.white,
  BotChooser? bot,
  HintChooser? hinter,
  MatchStore? store,
  void Function(MatchSummary)? onFinished,
  bool autoConfirm = true,
}) =>
    MatchController.newGame(
      level: BotLevel.amateur,
      human: human,
      bot: bot ?? scripted(['e7e5', 'b8c6', 'g8f6', 'f8c5']),
      hinter: hinter ?? quickHint,
      wait: (_) async {},
      store: store,
      onFinished: onFinished,
      autoConfirm: autoConfirm,
    );

void main() {
  test('откаты: считаются, сохраняются с партией; несыгранный ход — не откат', () async {
    final c = newGame(autoConfirm: false);
    await c.start();
    c.tapSquare(sq('e2'));
    c.tapSquare(sq('e4'));
    await settle();
    expect(c.undoIsTakeBack, isFalse, reason: 'ход ещё не передан');
    await c.confirm();
    await settle();
    expect(c.undoIsTakeBack, isTrue);
    c.undo();
    await settle();
    expect(c.takeBacks, 1);
    expect(c.toJson()['takeBacks'], 1);
    c.dispose();
  });

  test('бой при взятии: ответ соперника ждёт конца схватки', () async {
    final waits = <Duration>[];
    const hold = Duration(milliseconds: 1500);
    // Белый ферзь бьёт чёрного, чёрный конь в ответ бьёт белого ферзя.
    final c = MatchController.fromPosition(
      fen: '4k3/8/2n5/3q4/8/8/3Q4/4K3 w - - 0 1',
      level: BotLevel.novice,
      bot: scripted(['c6d4']),
      wait: (d) async => waits.add(d),
    )..battleHold = (f) => f.captured != null ? hold : Duration.zero;
    await c.start();
    c.tapSquare(sq('d2'));
    c.tapSquare(sq('d5'));
    await settle();
    expect(c.game.uciMoves.first, 'd2d5');
    // Посадка своей фигуры — вместе со схваткой; только потом думает бот.
    expect(waits.any((d) => d >= hold), isTrue, reason: '$waits');
    c.dispose();
  });

  group('ход человека', () {
    test('белыми: выбор фигуры, цели, ход и ответ бота', () async {
      final c = newGame();
      await c.start();
      expect(c.value.phase, MatchPhase.humanMove);
      // Ходят 8 пешек и 2 коня.
      expect(c.value.movable, hasLength(10));
      c.tapSquare(sq('e2'));
      expect(c.value.selected, sq('e2'));
      expect(c.value.targets, {sq('e3'), sq('e4')});
      c.tapSquare(sq('e4'));
      await settle();
      expect(c.game.uciMoves, ['e2e4', 'e7e5']);
      expect(c.value.phase, MatchPhase.humanMove);
      expect(c.value.lastMove, (sq('e7'), sq('e5')));
      c.dispose();
    });

    test('чёрными: первым ходит бот', () async {
      final c = newGame(human: Side.black, bot: scripted(['d2d4']));
      await c.start();
      await settle();
      expect(c.game.uciMoves, ['d2d4']);
      expect(c.value.phase, MatchPhase.humanMove);
      expect(c.value.human, Side.black);
      c.dispose();
    });

    test('фигура без ходов — сообщение, выбор снят', () async {
      final c = newGame();
      await c.start();
      c.tapSquare(sq('a1'));
      expect(c.value.notice, MatchNotice.cannotMove);
      expect(c.value.selected, isNull);
      c.dispose();
    });

    test('перетаскивание: ход на допустимую клетку принят, на недопустимую — нет', () async {
      final c = newGame(autoConfirm: false);
      await c.start();
      expect(c.drop(sq('g1'), sq('g3')), isFalse);
      expect(c.drop(sq('g1'), sq('f3')), isTrue);
      expect(c.value.canConfirm, isTrue);
      expect(c.value.flight?.duration, Duration.zero, reason: 'фигура уже в руке — без полёта');
      c.dispose();
    });

    test('без автопередачи: отмена возвращает позицию, «Готово» передаёт ход', () async {
      final c = newGame(autoConfirm: false);
      await c.start();
      c.tapSquare(sq('d2'));
      c.tapSquare(sq('d4'));
      expect(c.value.canUndo, isTrue);
      expect(c.value.game.ply, 1);
      expect(c.game.ply, 0, reason: 'ход ещё не передан');
      c.undo();
      expect(c.value.game.ply, 0);
      expect(c.value.flight?.reverse, isTrue);
      expect(c.value.movable, hasLength(10));
      c.tapSquare(sq('d2'));
      c.tapSquare(sq('d4'));
      await c.confirm();
      await settle();
      expect(c.game.uciMoves, ['d2d4', 'e7e5']);
      c.dispose();
    });
  });

  group('особые ходы', () {
    test('превращение: выбор фигуры, отказ оставляет пешку', () async {
      final c = MatchController.fromPosition(fen: '8/P6k/8/8/8/8/8/K7 w - - 0 1', level: BotLevel.novice, wait: (_) async {});
      c.autoConfirm = false;
      await c.start();
      c.tapSquare(sq('a7'));
      c.tapSquare(sq('a8'));
      expect(c.value.promotion, (sq('a7'), sq('a8')));
      expect(c.value.scene.movable, isEmpty, reason: 'пока выбирают фигуру, доска не принимает ходы');
      c.choosePromotion(null);
      expect(c.value.promotion, isNull);
      expect(c.value.game.ply, 0);
      c.tapSquare(sq('a7'));
      c.tapSquare(sq('a8'));
      c.choosePromotion(Role.knight);
      expect(c.value.game.pieceAt(sq('a8'))?.role, Role.knight);
      c.dispose();
    });

    test('рокировка: ладья летит вместе с королём', () async {
      final c = MatchController.fromPosition(fen: 'r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1', level: BotLevel.novice, wait: (_) async {});
      c.autoConfirm = false;
      await c.start();
      c.tapSquare(sq('e1'));
      expect(c.value.targets, containsAll([sq('g1'), sq('c1')]));
      c.tapSquare(sq('g1'));
      final f = c.value.flight!;
      expect((f.rookFrom, f.rookTo), (sq('h1'), sq('f1')));
      expect(c.value.game.sans.last, 'O-O');
      c.dispose();
    });

    test('взятие на проходе: взятая пешка — не на клетке хода', () async {
      final c = MatchController.fromPosition(
        fen: 'rnbqkbnr/ppp1p1pp/8/3pPp2/8/8/PPPP1PPP/RNBQKBNR w KQkq f6 0 3',
        level: BotLevel.novice,
        wait: (_) async {},
      );
      c.autoConfirm = false;
      await c.start();
      c.tapSquare(sq('e5'));
      c.tapSquare(sq('f6'));
      final f = c.value.flight!;
      expect(f.capturedAt, sq('f5'));
      expect(f.captured?.role, Role.pawn);
      c.dispose();
    });
  });

  group('конец партии', () {
    test('мат человеком: итог и сводка', () async {
      MatchSummary? summary;
      final c = MatchController.fromPosition(
        fen: '6k1/5ppp/8/8/8/8/8/R5K1 w - - 0 1',
        level: BotLevel.master,
        wait: (_) async {},
        onFinished: (s) => summary = s,
      );
      await c.start();
      c.tapSquare(sq('a1'));
      c.tapSquare(sq('a8'));
      await settle();
      expect(c.value.phase, MatchPhase.over);
      expect(c.value.result, const GameResult(GameEnd.checkmate, winner: Side.white));
      expect(summary?.humanWon, isTrue);
      expect(summary?.checkmate, isTrue);
      expect(summary?.mateBy, Role.rook);
      c.dispose();
    });

    test('сдача: итог и пометка в сохранении до стирания', () async {
      final store = MemoryStore();
      MatchSummary? summary;
      final c = newGame(store: store, onFinished: (s) => summary = s);
      await c.start();
      c.tapSquare(sq('e2'));
      c.tapSquare(sq('e4'));
      await settle();
      expect(store.saved, isNotNull);
      await c.resign();
      await settle();
      expect(summary?.resigned, isTrue);
      expect(summary?.result, const GameResult(GameEnd.resign, winner: Side.black));
      expect(store.saved, isNull);
      expect(store.clears, 1);
      c.dispose();
    });
  });

  group('бот', () {
    test('недопустимый ход бота заменяется допустимым', () async {
      final c = newGame(bot: (g, l) async => NormalMove.fromUci('e7e1'));
      await c.start();
      c.tapSquare(sq('e2'));
      c.tapSquare(sq('e4'));
      await settle();
      expect(c.game.ply, 2);
      expect(c.value.phase, MatchPhase.humanMove);
      c.dispose();
    });

    test('ошибка бота не вешает партию', () async {
      final errors = <FlutterErrorDetails>[];
      final old = reportError;
      reportError = errors.add;
      addTearDown(() => reportError = old);
      final c = newGame(bot: (g, l) async => throw StateError('движок упал'));
      await c.start();
      c.tapSquare(sq('e2'));
      c.tapSquare(sq('e4'));
      await settle();
      expect(c.game.ply, 2);
      expect(errors.single.exception, isA<StateError>());
      c.dispose();
    });

    test('ошибка подсказки — запасной ход вместо падения', () async {
      final errors = <FlutterErrorDetails>[];
      final old = reportError;
      reportError = errors.add;
      addTearDown(() => reportError = old);
      final c = newGame(hinter: (g) async => throw StateError('нет движка'));
      await c.start();
      // Запасная подсказка — ход без движка: стрелка всё равно появится.
      expect(await c.showHint(), isTrue);
      expect(c.value.hint, isNotNull);
      expect(c.value.hintBusy, isFalse);
      expect(errors.single.exception, isA<StateError>());
      c.dispose();
    });
  });

  test('подсказка: стрелка, выбранная фигура и счёт в сводке', () async {
    MatchSummary? summary;
    final c = newGame(hinter: (g) async => g.parseUci('g1f3'), onFinished: (s) => summary = s);
    await c.start();
    expect(await c.showHint(), isTrue);
    expect(c.value.hint, (sq('g1'), sq('f3')));
    expect(c.value.selected, sq('g1'));
    expect(c.value.targets, contains(sq('f3')));
    await c.resign();
    expect(summary?.usedHints, 1);
    c.dispose();
  });

  test('вдвоём: после хода доска поворачивается к чёрным', () async {
    final c = MatchController.duo(wait: (_) async {});
    await c.start();
    expect(c.value.human, Side.white);
    c.tapSquare(sq('e2'));
    c.tapSquare(sq('e4'));
    await settle();
    expect(c.value.human, Side.black);
    expect(c.value.phase, MatchPhase.humanMove);
    expect(await c.showHint(), isFalse, reason: 'вдвоём подсказок нет');
    c.dispose();
  });

  group('взять ход назад', () {
    test('против компьютера: отменяются его ответ и свой ход', () async {
      final store = MemoryStore();
      final c = newGame(store: store);
      await c.start();
      expect(c.value.canUndo, isFalse, reason: 'в начале партии брать нечего');
      c.tapSquare(sq('e2'));
      c.tapSquare(sq('e4'));
      await settle();
      expect(c.game.uciMoves, ['e2e4', 'e7e5']);
      expect(c.value.canUndo, isTrue);
      c.undo();
      await settle();
      expect(c.game.ply, 0);
      expect(c.value.phase, MatchPhase.humanMove);
      expect(c.value.movable, hasLength(10));
      expect(c.takeBacks, 1);
      expect(store.saved!['game'].toString(), isNot(contains('e2e4')), reason: 'сохранение — без отменённых ходов');
      // Можно сыграть иначе.
      c.tapSquare(sq('d2'));
      c.tapSquare(sq('d4'));
      await settle();
      expect(c.game.uciMoves.first, 'd2d4');
      c.dispose();
    });

    test('чёрными: первый ход компьютера не отменяется', () async {
      final c = newGame(human: Side.black, bot: scripted(['e2e4', 'g1f3']));
      await c.start();
      await settle();
      expect(c.value.canUndo, isFalse);
      c.tapSquare(sq('e7'));
      c.tapSquare(sq('e5'));
      await settle();
      expect(c.value.canUndo, isTrue);
      c.undo();
      await settle();
      expect(c.game.uciMoves, ['e2e4']);
      expect(c.value.canUndo, isFalse);
      c.dispose();
    });

    test('вдвоём: отменяется последний ход, ход снова у сходившего', () async {
      final c = MatchController.duo(wait: (_) async {});
      await c.start();
      c.tapSquare(sq('e2'));
      c.tapSquare(sq('e4'));
      await settle();
      expect(c.value.human, Side.black);
      c.undo();
      await settle();
      expect(c.game.ply, 0);
      expect(c.value.human, Side.white);
      c.dispose();
    });

    test('в турнире — нельзя', () async {
      final c = newGame()..allowTakeBack = false;
      await c.start();
      c.tapSquare(sq('e2'));
      c.tapSquare(sq('e4'));
      await settle();
      expect(c.value.canUndo, isFalse);
      c.undo();
      await settle();
      expect(c.game.ply, 2);
      c.dispose();
    });
  });

  test('сохранение и продолжение: та же позиция, тот же цвет', () async {
    final store = MemoryStore();
    final c = newGame(human: Side.black, store: store, bot: scripted(['e2e4', 'g1f3']));
    await c.start();
    await settle();
    c.tapSquare(sq('c7'));
    c.tapSquare(sq('c5'));
    await settle();
    final json = store.saved!;
    c.dispose();
    final r = MatchController.resume(json, bot: scripted(['d2d4']), wait: (_) async {})!;
    expect(r.game.uciMoves, ['e2e4', 'c7c5', 'g1f3']);
    expect(r.human, Side.black);
    await r.start();
    expect(r.value.phase, MatchPhase.humanMove);
    r.dispose();
  });
}
