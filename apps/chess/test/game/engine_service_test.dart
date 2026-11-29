import 'dart:async';

import 'package:chess/features/game/engine_service.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Движок-заглушка: отвечает на рукопожатие; на поиск — [best] или молчит.
final class _Channel implements UciChannel {
  _Channel(this.best, {this.handshake = true});

  final String? best;
  final bool handshake;
  final _out = StreamController<String>();
  bool closed = false;

  @override
  Stream<String> get output => _out.stream;

  @override
  void send(String c) => scheduleMicrotask(() {
        if (_out.isClosed) return;
        if (c == 'uci' && handshake) _out.add('uciok');
        if (c == 'isready') _out.add('readyok');
        if (c.startsWith('go') && best != null) _out.add('bestmove $best');
      });

  @override
  Future<void> close() async {
    closed = true;
    await _out.close();
  }
}

void main() {
  test('зависший движок: запасной ход, перезапуск, следующий ход — от нового движка', () async {
    final errors = <FlutterErrorDetails>[];
    final old = FlutterError.onError;
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = old);
    final channels = <_Channel>[_Channel(null), _Channel('d2d4')];
    var opened = 0;
    final e = EngineService(
      channel: () async => channels[opened++],
      searchLimit: const Duration(milliseconds: 100),
    );
    final g = ChessGame.initial();
    final first = await e.choose(g, BotLevel.master);
    expect(g.isLegal(first), isTrue, reason: 'запасной ход');
    expect(e.restarts, 1);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(channels.first.closed, isTrue, reason: 'старый движок закрыт');
    final second = await e.choose(g, BotLevel.master);
    expect(second.uci, 'd2d4');
    expect(opened, 2);
    expect(errors, hasLength(1));
  });

  test('таймаут UCI закрывает канал до повторного запуска в следующей партии', () async {
    final errors = <FlutterErrorDetails>[];
    final old = FlutterError.onError;
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = old);
    final stalled = _Channel(null, handshake: false);
    final working = _Channel('e2e4');
    var opened = 0;
    final engine = EngineService(
      channel: () async {
        if (++opened == 1) return stalled;
        expect(stalled.closed, isTrue);
        return working;
      },
      handshakeLimit: const Duration(milliseconds: 20),
    );
    final game = ChessGame.initial();
    final first = await engine.choose(game, BotLevel.novice);
    expect(game.isLegal(first), isTrue);
    expect(engine.failed, isTrue);
    expect(stalled.closed, isTrue);
    expect(errors.single.exception, isA<TimeoutException>());

    await engine.newGame();
    expect((await engine.choose(game, BotLevel.master)).uci, 'e2e4');
    expect(engine.failed, isFalse);
    await engine.close();
  });

  test('движок не поднялся: запасной ход; новая партия пробует снова', () async {
    final errors = <FlutterErrorDetails>[];
    final old = FlutterError.onError;
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = old);
    var opened = 0;
    final e = EngineService(channel: () async {
      opened++;
      if (opened == 1) throw StateError('плагин не загрузился');
      return _Channel('e2e4');
    });
    final g = ChessGame.initial();
    expect(g.isLegal(await e.choose(g, BotLevel.novice)), isTrue);
    expect(e.failed, isTrue);
    await e.newGame();
    expect((await e.choose(g, BotLevel.master)).uci, 'e2e4');
    expect(e.failed, isFalse);
  });
}
