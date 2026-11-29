import 'dart:async';
import 'dart:math';

import 'package:chess_engine/chess_engine.dart';
import 'package:test/test.dart';

/// Движок-заглушка: отвечает на команды по сценарию.
final class FakeChannel implements UciChannel {
  FakeChannel({this.bestMove = 'e2e4', this.cp = 31});

  final _out = StreamController<String>();
  final List<String> received = [];
  String bestMove;
  int cp;

  @override
  Stream<String> get output => _out.stream;

  @override
  void send(String command) {
    received.add(command);
    // Ответ — на следующем микротике, как у настоящего процесса.
    scheduleMicrotask(() {
      if (_out.isClosed) return;
      if (command == 'uci') {
        _out.add('id name FakeFish 1\nuciok');
      } else if (command == 'isready') {
        _out.add('readyok');
      } else if (command.startsWith('go')) {
        _out.add('info string NNUE evaluation using nn.nnue');
        _out.add('info depth 1 seldepth 1 multipv 1 score cp 10 nodes 20 pv d2d4');
        _out.add('info depth 2 seldepth 3 multipv 1 score cp $cp nodes 90 pv $bestMove e7e5');
        _out.add('bestmove $bestMove ponder e7e5');
      }
    });
  }

  @override
  Future<void> close() => _out.close();
}

void main() {
  group('разбор info', () {
    test('оценка и вариант', () {
      final l = UciLine.parse(
          'info depth 12 seldepth 18 multipv 2 score cp -34 nodes 1000 nps 5 tbhits 0 time 3 pv e2e4 e7e5 g1f3')!;
      expect(l.depth, 12);
      expect(l.multipv, 2);
      expect(l.score.cp, -34);
      expect(l.pv, ['e2e4', 'e7e5', 'g1f3']);
    });

    test('мат и граница оценки', () {
      final l = UciLine.parse('info depth 9 score mate -3 lowerbound nodes 5 pv h7h8')!;
      expect(l.score.mate, -3);
      expect(l.score.value, -99997);
      expect(UciScore.mate(2).value, greaterThan(UciScore.cp(5000).value));
    });

    test('служебные строки пропускаются', () {
      expect(UciLine.parse('info string NNUE evaluation'), isNull);
      expect(UciLine.parse('info depth 5 currmove e2e4 currmovenumber 1'), isNull);
    });
  });

  group('UciEngine', () {
    test('рукопожатие и имя движка', () async {
      final ch = FakeChannel();
      final e = UciEngine(ch);
      await e.start();
      expect(e.name, 'FakeFish 1');
      expect(ch.received, ['uci', 'isready']);
      await e.dispose();
    });

    test('поиск: опции, позиция, ход и оценка', () async {
      final ch = FakeChannel(bestMove: 'g1f3', cp: 42);
      final e = UciEngine(ch);
      await e.start();
      final r = await e.go(
        fen: kInitialFEN,
        moves: ['e2e4', 'e7e5'],
        depth: 8,
        options: {'Skill Level': 3},
      );
      expect(r.bestMove, 'g1f3');
      expect(r.score?.cp, 42);
      expect(ch.received, containsAllInOrder([
        'setoption name Skill Level value 3',
        'setoption name MultiPV value 1',
        'isready',
        'position fen $kInitialFEN moves e2e4 e7e5',
        'go depth 8',
      ]));
      await e.dispose();
    });

    test('поиски идут по очереди', () async {
      final ch = FakeChannel();
      final e = UciEngine(ch);
      await e.start();
      final a = e.go(fen: kInitialFEN, movetimeMs: 10);
      final b = e.go(fen: kInitialFEN, moves: ['e2e4'], movetimeMs: 10);
      final rs = await Future.wait([a, b]);
      expect(rs, hasLength(2));
      final gos = ch.received.where((c) => c.startsWith('go')).length;
      expect(gos, 2);
      final firstGo = ch.received.indexOf('go movetime 10');
      final secondPos = ch.received.indexOf('position fen $kInitialFEN moves e2e4');
      expect(secondPos, greaterThan(firstGo));
      await e.dispose();
    });

    test('bestmove (none) — хода нет', () async {
      final ch = FakeChannel(bestMove: '(none)');
      final e = UciEngine(ch);
      await e.start();
      final r = await e.go(fen: kInitialFEN, depth: 1);
      expect(r.bestMove, isNull);
      await e.dispose();
    });
  });

  group('ChessBot', () {
    test('ход движка становится ходом бота', () async {
      final e = UciEngine(FakeChannel(bestMove: 'd2d4'));
      await e.start();
      final bot = ChessBot(e, random: Random(1));
      final m = await bot.chooseMove(ChessGame.initial(), BotLevel.master);
      expect(m.uci, 'd2d4');
      await e.dispose();
    });

    test('недопустимый ход движка заменяется допустимым', () async {
      final e = UciEngine(FakeChannel(bestMove: 'e2e5'));
      await e.start();
      final bot = ChessBot(e, random: Random(1));
      final g = ChessGame.initial();
      final m = await bot.chooseMove(g, BotLevel.master);
      expect(g.isLegal(m), isTrue);
      await e.dispose();
    });

    test('подсказка в полную силу', () async {
      final ch = FakeChannel(bestMove: 'g1f3', cp: 25);
      final e = UciEngine(ch);
      await e.start();
      final h = await ChessBot(e).hint(ChessGame.initial());
      expect(h?.move.uci, 'g1f3');
      expect(h?.score?.cp, 25);
      expect(ch.received, contains('setoption name Skill Level value 20'));
      expect(ch.received, contains('setoption name UCI_LimitStrength value false'));
      await e.dispose();
    });

    test('единственный ход — без движка', () async {
      final ch = FakeChannel();
      final e = UciEngine(ch);
      await e.start();
      // Шах ладьёй, у чёрного короля один отход.
      final g = ChessGame.fromFen('k7/8/1K6/8/8/8/8/R7 b - - 0 1');
      final m = await ChessBot(e).chooseMove(g, BotLevel.novice);
      expect(m.uci, 'a8b8');
      expect(ch.received.where((c) => c.startsWith('go')), isEmpty);
      await e.dispose();
    });
  });

  group('найдено аудитом: умерший движок', () {
    test('движок завершился посреди поиска — поиск и очередь получают ошибку', () async {
      final out = StreamController<String>();
      final ch = _DeadChannel(out);
      final e = UciEngine(ch);
      final hs = e.start();
      out.add('uciok');
      // readyok не приходит: процесс умирает.
      await Future<void>.delayed(Duration.zero);
      final queued = e.go(fen: kInitialFEN, depth: 1);
      await out.close();
      await expectLater(hs, throwsStateError);
      await expectLater(queued, throwsStateError);
      expect(e.isDead, isTrue);
      await Future.wait([e.dispose(), e.dispose()]);
      expect(ch.closeCalls, 1);
    });

    test('dispose во время ожидания readyok не оставляет висящих Future', () async {
      final out = StreamController<String>();
      final e = UciEngine(_DeadChannel(out));
      final hs = e.start();
      out.add('uciok');
      await Future<void>.delayed(Duration.zero);
      await e.dispose();
      await expectLater(hs, throwsStateError);
    });
  });
}

/// Канал, который ничего не отвечает сам: вывод задаёт тест.
final class _DeadChannel implements UciChannel {
  _DeadChannel(this._out);

  final StreamController<String> _out;
  int closeCalls = 0;

  @override
  Stream<String> get output => _out.stream;

  @override
  void send(String command) {}

  @override
  Future<void> close() async {
    closeCalls++;
    if (!_out.isClosed) await _out.close();
  }
}

