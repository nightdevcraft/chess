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
  final _output = StreamController<String>.broadcast(sync: true);
  final commands = <String>[];
  final probed = Completer<void>();
  final quitting = Completer<void>();
  int drops = 0;
  bool answerUci = true;
  bool answerReady = true;

  void emit(String line) => _output.add(line);

  @override
  Completer<Stockfish>? get completer => null;

  @override
  Stream<String> get stdout => _output.stream;

  @override
  Stream<String> get stderr => const Stream.empty();

  @override
  set stdin(String command) {
    commands.add(command);
    if (command == 'uci' && !probed.isCompleted) probed.complete();
    if (drops > 0) {
      drops--;
      return;
    }
    switch (command) {
      case 'uci' when answerUci:
        _output.add('id name Test Stockfish\nuciok');
      case 'isready' when answerReady:
        _output.add('readyok');
      case 'quit':
        quitting.complete();
    }
  }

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
    expect(first.commands, ['uci', 'quit']);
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
    expect(second.commands, ['uci']);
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
    first.drops = 1;
    first.state.value = StockfishState.ready;
    await first.quitting.future;
    expect(first.commands, ['isready', 'isready', 'quit']);
    expect(started, isFalse);

    await first.exit();
    final replacement = await retry;
    expect(started, isTrue);
    await second.exit();
    await replacement.close();
  });

  test('канал повторяет uci при потере первой команды без баннера', () async {
    final stockfish = _Stockfish()..drops = 1;
    final channel = await PluginChannel.start(create: () => stockfish);
    expect(stockfish.commands, ['uci', 'uci']);

    stockfish.answerReady = false;
    final engine = UciEngine(channel);
    var started = false;
    final starting = engine.start().then((_) => started = true);
    await Future<void>.delayed(Duration.zero);
    expect(stockfish.commands, ['uci', 'uci', 'uci', 'isready']);
    stockfish.emit('uciok');
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(started, isFalse);
    expect(stockfish.commands, ['uci', 'uci', 'uci', 'isready']);
    stockfish.emit('readyok');
    await starting;
    expect(engine.name, 'Test Stockfish');

    final searching = engine.go(fen: ChessGame.initial().fen, depth: 1);
    await Future<void>.delayed(Duration.zero);
    stockfish.emit('uciok');
    await Future<void>.delayed(Duration.zero);
    expect(stockfish.commands.last, 'isready');
    stockfish.emit('readyok');
    await Future<void>.delayed(Duration.zero);
    expect(stockfish.commands.last, 'go depth 1');
    stockfish.emit('bestmove e2e4');
    expect((await searching).bestMove, 'e2e4');

    final shutdown = engine.dispose();
    await stockfish.exit();
    await shutdown;
    expect(stockfish.commands.last, 'quit');
  });

  test('немедленный uciok останавливает повторы и допускает штатный quit', () async {
    final stockfish = _Stockfish();
    final channel = await PluginChannel.start(create: () => stockfish);
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(stockfish.commands, ['uci']);

    final shutdown = channel.close();
    await stockfish.quitting.future;
    await stockfish.exit();
    await shutdown;
    expect(stockfish.commands, ['uci', 'quit']);
  });

  test('таймаут прекращает повторы uci и проверяет ввод перед quit', () async {
    final stockfish = _Stockfish()..answerUci = false;
    await expectLater(
      PluginChannel.start(create: () => stockfish, timeout: const Duration(milliseconds: 125)),
      throwsA(isA<TimeoutException>()),
    );
    await stockfish.quitting.future;
    expect(stockfish.commands.where((command) => command == 'uci').length, greaterThan(1));
    final commands = List.of(stockfish.commands);
    expect(commands.skip(commands.length - 2), ['isready', 'quit']);
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(stockfish.commands, commands);
    await stockfish.exit();
  });

  test('отмена запуска прекращает uci и закрывает запущенный движок', () async {
    final stockfish = _Stockfish()..answerUci = false;
    final cancelled = Completer<void>();
    final starting = PluginChannel.start(create: () => stockfish, cancelled: cancelled.future);
    final rejected = expectLater(starting, throwsStateError);
    await stockfish.probed.future;
    cancelled.complete();
    await rejected;
    await stockfish.quitting.future;
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(stockfish.commands, ['uci', 'isready', 'quit']);
    await stockfish.exit();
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
