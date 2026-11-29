import 'dart:async';

import 'package:chess/features/game/engine_service.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockfish_chess_engine/stockfish_chess_engine.dart';
import 'package:stockfish_chess_engine/stockfish_chess_engine_state.dart';

/// Движок-заглушка: отвечает на рукопожатие; на поиск — [best] или молчит.
final class _Channel implements UciChannel {
  _Channel(this.best, {this.handshake = true, this.exited});

  final String? best;
  final bool handshake;
  final Completer<void>? exited;
  final searching = Completer<void>();
  final closing = Completer<void>();
  final _out = StreamController<String>.broadcast();
  bool closed = false;

  @override
  Stream<String> get output => _out.stream;

  @override
  void send(String c) => scheduleMicrotask(() {
    if (_out.isClosed) return;
    if (c == 'uci' && handshake) _out.add('uciok');
    if (c == 'isready') _out.add('readyok');
    if (!c.startsWith('go')) return;
    if (!searching.isCompleted) searching.complete();
    if (best != null) _out.add('bestmove $best');
  });

  @override
  Future<void> close() async {
    closing.complete();
    await exited?.future;
    closed = true;
    await _out.close();
  }
}

final class _Stockfish implements Stockfish {
  _Stockfish([StockfishState initial = StockfishState.ready]) : state = ValueNotifier(initial);

  @override
  final ValueNotifier<StockfishState> state;
  final _output = StreamController<String>.broadcast();
  final commands = <String>[];

  @override
  Completer<Stockfish>? get completer => null;

  @override
  Stream<String> get stdout => _output.stream;

  @override
  Stream<String> get stderr => const Stream.empty();

  @override
  set stdin(String command) => commands.add(command);

  @override
  void dispose() => fail('early dispose releases the plugin singleton');

  Future<void> exit() {
    state.value = StockfishState.disposed;
    return _output.close();
  }
}

void main() {
  test('канал отправляет quit один раз и ждёт подтверждения завершения', () async {
    final first = _Stockfish();
    final channel = await PluginChannel.start(create: () => first);
    final engine = UciEngine(channel);
    final shutdown = engine.dispose();
    expect(channel.close(), same(channel.close()));

    var started = 0;
    final second = _Stockfish();
    Stockfish create() {
      started++;
      return second;
    }

    await expectLater(
      PluginChannel.start(create: create, timeout: const Duration(milliseconds: 15)),
      throwsA(isA<TimeoutException>()),
    );
    expect(first.commands, ['quit']);
    expect(started, 0);

    // Само изменение состояния без закрытия вывода не подтверждает выход.
    first.state.value = StockfishState.error;
    final retry = PluginChannel.start(create: create);
    await Future<void>.delayed(Duration.zero);
    expect(started, 0);

    await first.exit();
    await shutdown;
    final replacement = await retry;
    expect(started, 1);
    await second.exit();
    await replacement.close();
    expect(second.commands, isEmpty);
  });

  test('запоздалый запуск ждёт ready, отправляет quit и сохраняет блокировку до выхода', () async {
    final first = _Stockfish(StockfishState.starting);
    await expectLater(
      PluginChannel.start(create: () => first, timeout: const Duration(milliseconds: 15)),
      throwsA(isA<TimeoutException>()),
    );
    var started = false;
    final second = _Stockfish();
    final retry = PluginChannel.start(
      create: () {
        started = true;
        return second;
      },
    );
    expect(first.commands, isEmpty);
    first.state.value = StockfishState.ready;
    await Future<void>.delayed(Duration.zero);
    expect(first.commands, ['quit']);
    expect(started, isFalse);

    await first.exit();
    final replacement = await retry;
    expect(started, isTrue);
    await second.exit();
    await replacement.close();
  });

  test('две ошибки старого движка дают один перезапуск, закрытие ограничено по времени', () async {
    final errors = <FlutterErrorDetails>[];
    final old = FlutterError.onError;
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = old);
    final exited = Completer<void>();
    final stalled = _Channel(null, exited: exited);
    final working = _Channel('a2a3');
    var opened = 0;
    final engine = EngineService(
      channel: () async => [stalled, working][opened++],
      handshakeLimit: const Duration(milliseconds: 30),
      searchLimit: const Duration(milliseconds: 20),
    );
    final game = ChessGame.initial();
    final move = engine.choose(game, BotLevel.master);
    await stalled.searching.future;
    final hint = engine.hint(game);
    expect(game.isLegal(await move), isTrue);
    expect(game.isLegal((await hint)!), isTrue);
    expect(engine.restarts, 1);
    expect(errors, hasLength(1));

    final results = await Future.wait([engine.choose(game, BotLevel.master), engine.hint(game)]);
    expect(results.every((move) => move != null && game.isLegal(move)), isTrue);
    await Future.wait([engine.close(), engine.close()]);
    expect(opened, 1);

    exited.complete();
    expect((await engine.choose(game, BotLevel.master)).uci, 'a2a3');
    expect((await engine.hint(game))?.uci, 'a2a3');
    expect(opened, 2);
    expect(engine.restarts, 1);
    await engine.close();
  });

  test('закрытие во время открытия канала блокирует следующий запуск до его выхода', () async {
    final opening = Completer<UciChannel>();
    final openingRequested = Completer<void>();
    final exited = Completer<void>();
    final stalled = _Channel(null, exited: exited);
    final working = _Channel('a2a3');
    var opened = 0;
    final engine = EngineService(
      channel: () {
        if (++opened == 1) {
          openingRequested.complete();
          return opening.future;
        }
        return Future.value(working);
      },
    );
    final game = ChessGame.initial();
    final first = engine.choose(game, BotLevel.master);
    await openingRequested.future;
    final shutdown = engine.close();
    final next = engine.choose(game, BotLevel.master);
    opening.complete(stalled);

    expect(game.isLegal(await first), isTrue);
    await stalled.closing.future;
    expect(opened, 1);
    exited.complete();
    await shutdown;
    expect((await next).uci, 'a2a3');
    expect(opened, 2);
    await engine.close();
  });

  test('зависший движок: запасной ход, перезапуск, следующий ход — от нового движка', () async {
    final errors = <FlutterErrorDetails>[];
    final old = FlutterError.onError;
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = old);
    final channels = <_Channel>[_Channel(null), _Channel('d2d4')];
    var opened = 0;
    final e = EngineService(channel: () async => channels[opened++], searchLimit: const Duration(milliseconds: 100));
    final g = ChessGame.initial();
    final first = await e.choose(g, BotLevel.master);
    expect(g.isLegal(first), isTrue, reason: 'запасной ход');
    expect(e.restarts, 1);
    await channels.first.closing.future;
    final second = await e.choose(g, BotLevel.master);
    expect(second.uci, 'd2d4');
    expect(opened, 2);
    expect(channels.first.closed, isTrue, reason: 'старый движок закрыт');
    expect(errors, hasLength(1));
  });

  test('таймаут UCI закрывает канал до повторного запуска в следующей партии', () async {
    final errors = <FlutterErrorDetails>[];
    final old = FlutterError.onError;
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = old);
    final exited = Completer<void>();
    final stalled = _Channel(null, handshake: false, exited: exited);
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
    await stalled.closing.future;
    expect(stalled.closed, isFalse);
    expect(errors.single.exception, isA<TimeoutException>());

    await engine.newGame();
    expect(opened, 1);
    exited.complete();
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
    final e = EngineService(
      channel: () async {
        opened++;
        if (opened == 1) throw StateError('плагин не загрузился');
        return _Channel('e2e4');
      },
    );
    final g = ChessGame.initial();
    expect(g.isLegal(await e.choose(g, BotLevel.novice)), isTrue);
    expect(e.failed, isTrue);
    await e.newGame();
    expect((await e.choose(g, BotLevel.master)).uci, 'e2e4');
    expect(e.failed, isFalse);
  });
}
