import 'dart:async';

import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:stockfish_chess_engine/stockfish_chess_engine.dart';
import 'package:stockfish_chess_engine/stockfish_chess_engine_state.dart';

/// Stockfish из Flutter-плагина как [UciChannel]. Плагин держит движок в
/// своих изолятах и отдаёт вывод целыми строками.
final class PluginChannel implements UciChannel {
  PluginChannel._(this._sf) {
    _sf.state.addListener(_stateChanged);
    // Плагин закрывает stdout при получении результата stockfish_main.
    // StockfishState.error сам по себе может означать сбой запуска изолята.
    _sf.stdout.listen(null, onError: (Object _) {}, onDone: _outputClosed);
    _stateChanged();
  }

  static PluginChannel? _active;
  static const _probeInterval = Duration(milliseconds: 50);
  static const _lateStartLimit = Duration(seconds: 10);

  /// Запустить единственный нативный экземпляр и дождаться готовности.
  static Future<PluginChannel> start({
    Duration timeout = const Duration(seconds: 10),
    Future<void>? cancelled,
    @visibleForTesting Stockfish Function() create = Stockfish.new,
  }) async {
    final stopwatch = Stopwatch()..start();
    var previous = _active;
    while (previous != null) {
      await _untilCancelled(previous._exited.future, cancelled).timeout(timeout - stopwatch.elapsed);
      previous = _active;
    }
    if (stopwatch.elapsed >= timeout) throw TimeoutException('Stockfish не запустился', timeout);
    final channel = _active = PluginChannel._(create());
    try {
      await _untilCancelled(channel._startup.future, cancelled).timeout(timeout - stopwatch.elapsed);
      await channel._waitForInput(timeout - stopwatch.elapsed, cancelled: cancelled);
      return channel;
    } catch (_) {
      unawaited(channel.close());
      rethrow;
    }
  }

  static Future<void> _untilCancelled(Future<void> operation, Future<void>? cancelled) {
    if (cancelled == null) return operation;
    return Future.any([operation, cancelled.then<void>((_) => throw StateError('Запуск Stockfish отменён'))]);
  }

  final Stockfish _sf;
  final _startup = Completer<void>();
  final _exited = Completer<void>();
  Future<void>? _closing;
  bool _inputConfirmed = false;
  bool _quitSent = false;

  Future<void> _waitForInput(
    Duration timeout, {
    String command = 'uci',
    String acknowledgment = 'uciok',
    Future<void>? cancelled,
  }) async {
    if (_exited.isCompleted || _sf.state.value != StockfishState.ready) {
      throw StateError('Stockfish не запустился');
    }
    if (timeout <= Duration.zero) throw TimeoutException('Stockfish не ответил на $command', timeout);

    // ready относится к изолятам. После предыдущего выхода нативный
    // fakein ещё может быть закрыт и молча пропустить запись.
    final response = Completer<void>();
    final subscription = output.listen(
      (chunk) {
        if (chunk.split('\n').any((line) => line.trim() == acknowledgment) && !response.isCompleted) {
          _inputConfirmed = true;
          response.complete();
        }
      },
      onError: (Object error, StackTrace stack) {
        if (!response.isCompleted) response.completeError(error, stack);
      },
      onDone: () {
        if (!response.isCompleted) response.completeError(StateError('Stockfish завершился'));
      },
    );
    void stateChanged() {
      if (_sf.state.value != StockfishState.ready && !response.isCompleted) {
        response.completeError(StateError('Stockfish завершился'));
      }
    }

    void probe() {
      if (response.isCompleted) return;
      try {
        send(command);
      } catch (error, stack) {
        if (!response.isCompleted) response.completeError(error, stack);
      }
    }

    _sf.state.addListener(stateChanged);
    final retries = Timer.periodic(_probeInterval, (_) => probe());
    final deadline = Timer(timeout, () {
      if (!response.isCompleted) response.completeError(TimeoutException('Stockfish не ответил на $command', timeout));
    });
    try {
      probe();
      await _untilCancelled(response.future, cancelled);
    } finally {
      retries.cancel();
      deadline.cancel();
      _sf.state.removeListener(stateChanged);
      await subscription.cancel();
    }
  }

  void _stateChanged() {
    if (!_startup.isCompleted && _sf.state.value != StockfishState.starting) {
      _startup.complete();
    }
  }

  void _outputClosed() {
    _sf.state.removeListener(_stateChanged);
    if (!_startup.isCompleted) _startup.complete();
    if (identical(_active, this)) _active = null;
    _exited.complete();
  }

  @override
  Stream<String> get output => _sf.stdout;

  @override
  void send(String command) {
    if (_exited.isCompleted || _quitSent || _sf.state.value != StockfishState.ready) {
      return;
    }
    _sf.stdin = command;
    if (command == 'quit') _quitSent = true;
  }

  @override
  Future<void> close() => _closing ??= _close();

  Future<void> _close() async {
    await _startup.future;
    try {
      // При позднем запуске сначала проверяем, что quit попадёт в fakein.
      if (!_inputConfirmed && !_exited.isCompleted && _sf.state.value == StockfishState.ready) {
        await _waitForInput(_lateStartLimit, command: 'isready', acknowledgment: 'readyok');
      }
      send('quit');
    } on TimeoutException {
      // Без ответа UCI нельзя подтвердить, что движок принял бы quit.
    } catch (error, stack) {
      FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stack, library: 'chess/engine'));
    }
    // dispose() плагина очищает singleton до завершения stockfish_main.
    // Ждём штатного закрытия stdout и сохраняем блокировку, пока его нет.
    await _exited.future;
  }
}

/// Движок приложения: поднимается лениво при первом ходе бота или
/// подсказке и живёт до закрытия приложения. Если Stockfish не поднялся,
/// завис или умер, бот ходит запасным ходом, а движок перезапускается —
/// партия не встаёт, и «Мастер» не остаётся слабым до конца сессии.
class EngineService {
  EngineService({
    Future<UciChannel> Function()? channel,
    this.searchLimit = const Duration(seconds: 6),
    this.handshakeLimit = const Duration(seconds: 10),
  }) : _open = channel;

  final Future<UciChannel> Function()? _open;

  /// Сколько ждём ответа на поиск, прежде чем считать движок зависшим. Меньше
  /// тайм-аута контроллера: тот получает запасной ход отсюда, а не по своему.
  final Duration searchLimit;

  /// Время ожидания запуска и UCI-рукопожатия.
  final Duration handshakeLimit;

  _EngineAttempt? _attempt;

  /// Закрытие прошлого движка: плагин допускает один экземпляр, новый
  /// поднимается только после него.
  Future<void> _closing = Future.value();

  /// Не поднялся ли движок — для метрики.
  bool failed = false;

  /// Сколько раз движок перезапускали — для метрики.
  int restarts = 0;

  _EngineAttempt _ensure() {
    final existing = _attempt;
    if (existing != null) return existing;
    final attempt = _attempt = _EngineAttempt();
    attempt.bot = _start(attempt, _closing);
    return attempt;
  }

  Future<ChessBot?> _start(_EngineAttempt attempt, Future<void> closing) async {
    final stopwatch = Stopwatch()..start();
    try {
      await closing.timeout(handshakeLimit);
    } on TimeoutException {
      if (identical(_attempt, attempt)) _attempt = null;
      return null;
    }
    if (!identical(_attempt, attempt)) return null;

    UciChannel? channel;
    UciEngine? engine;
    try {
      channel =
          await (_open?.call() ??
              PluginChannel.start(timeout: handshakeLimit - stopwatch.elapsed, cancelled: attempt.retired.future));
      if (!identical(_attempt, attempt)) {
        attempt.cleanup = channel.close().catchError((Object _) {});
        return null;
      }
      engine = UciEngine(channel);
      await engine.start().timeout(handshakeLimit - stopwatch.elapsed);
      if (identical(_attempt, attempt)) failed = false;
      return ChessBot(engine);
    } catch (error, stack) {
      final cleanup = engine != null ? engine.dispose() : channel?.close();
      if (cleanup != null) attempt.cleanup = cleanup.catchError((Object _) {});
      if (!identical(_attempt, attempt)) return null;
      attempt.failed = true;
      failed = true;
      FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stack, library: 'chess/engine'));
      return null;
    }
  }

  void _retire(_EngineAttempt attempt) {
    _attempt = null;
    attempt.retired.complete();
    _closing = Future.wait([_closing, attempt.close()]);
  }

  /// Закрыть движок (выход из приложения, горячий перезапуск).
  Future<void> close() async {
    final attempt = _attempt;
    if (attempt != null) _retire(attempt);
    try {
      await _closing.timeout(handshakeLimit);
    } on TimeoutException {
      // Блокировка нового запуска остаётся, пока старый канал закрывается.
    }
  }

  /// Поднять движок заранее — пока игрок смотрит на доску.
  void warmUp() => unawaited(_ensure().bot);

  /// Движок завис или умер: закрываем его, следующий запрос поднимет новый.
  void _restart(_EngineAttempt attempt, Object error, StackTrace stack) {
    if (!identical(_attempt, attempt)) return;
    restarts++;
    _retire(attempt);
    FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stack, library: 'chess/engine'));
  }

  Future<T> _ask<T>(Future<T> Function(ChessBot bot) query, T Function() fallback) async {
    final attempt = _ensure();
    final bot = await attempt.bot;
    if (bot == null || !identical(_attempt, attempt)) return fallback();
    try {
      return await query(bot).timeout(searchLimit);
    } catch (e, s) {
      _restart(attempt, e, s);
      return fallback();
    }
  }

  /// Ход бота уровня [level].
  Future<NormalMove> choose(ChessGame game, BotLevel level) =>
      _ask((bot) => bot.chooseMove(game, level), () => quickMove(game));

  /// Лучший ход для подсказки; `null` — не нашёлся.
  Future<NormalMove?> hint(ChessGame game) =>
      _ask((bot) async => (await bot.hint(game))?.move, () => game.isOver ? null : quickMove(game));

  /// Новая партия: движок сбрасывает хэш, чтобы прошлая не подсказывала.
  /// Если в прошлый раз движок не поднялся — пробуем снова.
  Future<void> newGame() async {
    final previous = _attempt;
    if (previous != null && previous.failed) _retire(previous);
    final attempt = _ensure();
    final bot = await attempt.bot;
    if (bot == null || !identical(_attempt, attempt)) return;
    try {
      await bot.engine.newGame().timeout(searchLimit);
    } catch (e, s) {
      _restart(attempt, e, s);
    }
  }
}

final class _EngineAttempt {
  final retired = Completer<void>();
  late final Future<ChessBot?> bot;
  Future<void>? cleanup;
  bool failed = false;

  Future<void> close() async {
    final running = await bot;
    await (running?.engine.dispose() ?? cleanup);
  }
}

final engineServiceProvider = Provider<EngineService>((ref) {
  final service = EngineService();
  // Плагин держит один экземпляр на процесс: без закрытия горячий
  // перезапуск в разработке упирается в живой старый движок.
  ref.onDispose(() => unawaited(service.close()));
  return service;
});
