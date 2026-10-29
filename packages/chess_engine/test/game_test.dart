import 'package:chess_engine/chess_engine.dart';
import 'package:test/test.dart';

ChessGame playAll(ChessGame g, String uci) {
  for (final m in uci.split(' ')) {
    g = g.playUci(m);
  }
  return g;
}

void main() {
  group('начало', () {
    test('20 ходов, ходят белые, итога нет', () {
      final g = ChessGame.initial();
      expect(g.allMoves(), hasLength(20));
      expect(g.turn, Side.white);
      expect(g.isOver, isFalse);
      expect(g.fen, kInitialFEN);
    });

    test('недопустимый ход отклоняется', () {
      final g = ChessGame.initial();
      expect(g.parseUci('e2e5'), isNull);
      expect(() => g.playUci('e2e5'), throwsArgumentError);
    });
  });

  group('окончание партии', () {
    test('детский мат', () {
      final g = playAll(ChessGame.initial(), 'f2f3 e7e5 g2g4 d8h4');
      expect(g.result, const GameResult(GameEnd.checkmate, winner: Side.black));
      expect(g.sans.last, 'Qh4#');
      expect(g.allMoves(), isEmpty);
      expect(g.targetsFrom(Square.fromName('e1')), isEmpty);
    });

    test('пат с позиции', () {
      final g = ChessGame.fromFen('k7/8/1Q6/8/8/8/8/7K b - - 0 1');
      expect(g.result, const GameResult(GameEnd.stalemate));
      expect(g.result!.isDraw, isTrue);
    });

    test('король против короля после взятия', () {
      final g = ChessGame.fromFen('k7/8/8/8/8/8/1r6/K7 w - - 0 1').playUci('a1b2');
      expect(g.result, const GameResult(GameEnd.insufficientMaterial));
    });

    test('троекратное повторение', () {
      final g = playAll(ChessGame.initial(), 'g1f3 g8f6 f3g1 f6g8 g1f3 g8f6 f3g1 f6g8');
      expect(g.result, const GameResult(GameEnd.threefold));
    });

    test('два повторения — ещё не ничья', () {
      final g = playAll(ChessGame.initial(), 'g1f3 g8f6 f3g1 f6g8');
      expect(g.isOver, isFalse);
    });

    test('50 ходов без взятий и пешек', () {
      final g = ChessGame.fromFen('k7/8/8/8/8/8/8/K6R w - - 99 80').playUci('h1h2');
      expect(g.result, const GameResult(GameEnd.fiftyMoves));
    });

    test('сдача ставит итог и не играется дальше', () {
      final g = ChessGame.initial().finish(const GameResult(GameEnd.resign, winner: Side.black));
      expect(g.isOver, isTrue);
      expect(g.allMoves(), isEmpty);
      expect(() => g.playUci('e2e4'), throwsArgumentError);
    });
  });

  group('особые ходы', () {
    const italian = 'e2e4 e7e5 g1f3 b8c6 f1c4 g8f6';

    test('рокировка: цель короля — g1, запись e1g1, SAN O-O', () {
      var g = playAll(ChessGame.initial(), italian);
      final e1 = Square.fromName('e1');
      expect(g.targetsFrom(e1), containsAll([Square.fromName('f1'), Square.fromName('g1')]));
      expect(g.targetsFrom(e1), isNot(contains(Square.fromName('h1'))));
      g = g.playUci('e1g1');
      expect(g.uciMoves.last, 'e1g1');
      expect(g.sans.last, 'O-O');
      expect(g.pieceAt(Square.fromName('f1'))?.role, Role.rook);
      expect(g.pieceAt(Square.fromName('g1'))?.role, Role.king);
    });

    test('рокировка, записанная как «король на ладью», хранится как e1g1', () {
      final g = playAll(ChessGame.initial(), italian);
      expect(g.parseUci('e1h1')?.uci, 'e1g1');
    });

    test('длинная рокировка из позиции', () {
      final g = ChessGame.fromFen('r3k3/8/8/8/8/8/8/R3K3 w Qq - 0 1').playUci('e1c1');
      expect(g.sans.last, 'O-O-O');
      expect(g.pieceAt(Square.fromName('d1'))?.role, Role.rook);
    });

    test('взятие на проходе', () {
      final g = playAll(ChessGame.initial(), 'e2e4 a7a6 e4e5 d7d5 e5d6');
      expect(g.sans.last, 'exd6');
      expect(g.pieceAt(Square.fromName('d5')), isNull);
      expect(g.lostBy(Side.black), [Role.pawn]);
    });

    test('превращение: нужно спросить фигуру, четыре варианта', () {
      final g = ChessGame.fromFen('8/P6k/8/8/8/8/8/K7 w - - 0 1');
      final a7 = Square.fromName('a7');
      final a8 = Square.fromName('a8');
      expect(g.isPromotion(a7, a8), isTrue);
      expect(g.allMoves().where((m) => m.from == a7), hasLength(4));
      final q = g.playUci('a7a8q');
      expect(q.pieceAt(a8)?.role, Role.queen);
      expect(q.sans.last, startsWith('a8=Q'));
      expect(q.materialBalance, 9);
    });
  });

  group('отмена и сохранение', () {
    test('отмена двух полуходов возвращает позицию', () {
      final g0 = playAll(ChessGame.initial(), 'e2e4 e7e5');
      final g = g0.playUci('g1f3').playUci('b8c6').undo(2);
      expect(g.fen, g0.fen);
      expect(g.sans, g0.sans);
    });

    test('отмена снимает мат', () {
      final g = playAll(ChessGame.initial(), 'f2f3 e7e5 g2g4 d8h4').undo();
      expect(g.isOver, isFalse);
      expect(g.turn, Side.black);
    });

    test('JSON туда и обратно', () {
      final g = playAll(ChessGame.initial(), 'e2e4 c7c5 g1f3 d7d6')
          .finish(const GameResult(GameEnd.resign, winner: Side.white));
      final back = ChessGame.fromJson(g.toJson());
      expect(back.fen, g.fen);
      expect(back.sans, g.sans);
      expect(back.result, g.result);
    });

    test('JSON с позиции и битым ходом обрывается на последнем допустимом', () {
      final back = ChessGame.fromJson({
        'fen': '8/P6k/8/8/8/8/8/K7 w - - 0 1',
        'moves': ['a7a8q', 'zzzz', 'h7g6'],
      });
      expect(back.startFen, '8/P6k/8/8/8/8/8/K7 w - - 0 1');
      expect(back.ply, 1);
    });
  });

  group('запасной ход', () {
    test('мат в один ход находится', () {
      // Мат ферзём на h7 при поддержке слона c2... проще: линейный мат ладьёй.
      final g = ChessGame.fromFen('6k1/5ppp/8/8/8/8/8/R5K1 w - - 0 1');
      expect(quickMove(g).uci, 'a1a8');
    });

    test('берёт незащищённого ферзя', () {
      final g = ChessGame.fromFen('4k3/8/8/3q4/8/8/3R4/4K3 w - - 0 1');
      expect(quickMove(g).uci, 'd2d5');
    });

    test('не ставит ферзя под бой', () {
      final g = ChessGame.fromFen('4k3/8/8/2p5/8/8/8/3QK3 w - - 0 1');
      expect(quickMove(g).uci, isNot('d1d4'));
      expect(g.isLegal(quickMove(g)), isTrue);
    });
  });

  test('повторение считается быстро и в длинной партии', () {
    var g = ChessGame.initial();
    final sw = Stopwatch()..start();
    // 49 ходов конями туда-сюда со сменой коней, без троекратного повтора.
    const cycle = ['g1f3', 'g8f6', 'b1c3', 'b8c6', 'f3g1', 'f6g8', 'c3b1', 'c6b8'];
    for (var i = 0; i < 4 && !g.isOver; i++) {
      for (final m in cycle) {
        if (g.isOver) break;
        g = g.playUci(m);
      }
    }
    expect(g.result?.end, GameEnd.threefold);
    expect(sw.elapsedMilliseconds, lessThan(500));
  });

  group('найдено аудитом', () {
    test('ход пешки на последнюю горизонталь без фигуры недопустим', () {
      final g = ChessGame.fromFen('8/P6k/8/8/8/8/8/K7 w - - 0 1');
      expect(g.parseUci('a7a8'), isNull);
      expect(g.isLegal(NormalMove.fromUci('a7a8')), isFalse);
      expect(g.parseUci('a7a8q'), isNotNull);
    });

    test('взятые фигуры считаются по ходам: превращение — не взятие', () {
      final g = ChessGame.fromFen('7k/P7/8/8/8/8/8/K7 w - - 0 1').playUci('a7a8q');
      expect(g.lostBy(Side.white), isEmpty);
      expect(g.lostBy(Side.black), isEmpty);
    });

    test('взятый превращённый ферзь — ферзь', () {
      final g = ChessGame.fromFen('1r5k/P7/8/8/8/8/8/K7 w - - 0 1').playUci('a7a8q').playUci('b8a8');
      expect(g.lostBy(Side.white), [Role.queen]);
    });
  });
}

