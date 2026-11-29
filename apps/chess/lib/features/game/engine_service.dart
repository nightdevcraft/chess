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
    _sf.stdout.listen(null, onDone: _outputClosed);
    _stateChanged();
  }

  static PluginChannel? _active;

  /// Запустить единственный нативный экземпляр и дождаться готовности.
  static Future<PluginChannel> start({
    Duration timeout = const Duration(seconds: 10),
    @visibleForTesting Stockfish Function() create = Stockfish.new,
  }) async {
    final stopwatch = Stopwatch()..start();
    var previous = _active;
    while (previous != null) {
      await previous._exited.future.timeout(timeout - stopwatch.elapsed);
      previous = _active;
    }
    final channel = _active = PluginChannel._(create());
    try {
      await channel._startup.future.timeout(timeout - stopwatch.elapsed);
      if (channel._exited.isCompleted || channel._sf.state.value != StockfishState.ready) {
        throw StateError('Stockfish не запустился');
      }
      return channel;
    } on TimeoutException {
      // Изоляты могут запуститься после тайм-аута. Закрываем движок,
      // когда он будет готов принять quit, и сохраняем блокировку запуска.
      unawaited(channel.close());
      rethrow;
    }
  }

  final Stockfish _sf;
  final _startup = Completer<void>();
  final _exited = Completer<void>();
  Future<void>? _closing;
  bool _quitSent = false;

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
      send('quit');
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
  }) : _open = channel ?? PluginChannel.start;

  final Future<UciChannel> Function() _open;

  /// Сколько ждём ответа на поиск, прежде чем считать движок зависшим. Меньше
  /// тайм-аута контроллера: тот получает запасной ход отсюда, а не по своему.
  final Duration searchLimit;

  /// Время ожидания UCI-рукопожатия после запуска нативного канала.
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
      channel = await _open();
      if (!identical(_attempt, attempt)) {
        attempt.cleanup = channel.close().catchError((Object _) {});
        return null;
      }
      engine = UciEngine(channel);
      await engine.start().timeout(handshakeLimit);
      if (identical(_attempt, attempt)) failed = false;
      return ChessBot(engine);
    } catch (error, stack) {
      final cleanup = engine != null ? engine.dispose() : channel?.close();
      if (cleanup != null) attempt.cleanup = cleanup.catchError((Object _) {});
      attempt.failed = true;
      if (identical(_attempt, attempt)) failed = true;
      FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stack, library: 'chess/engine'));
      return null;
    }
  }

  void _retire(_EngineAttempt attempt) {
    _attempt = null;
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
