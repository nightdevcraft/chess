import 'dart:async';

import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:stockfish_chess_engine/stockfish_chess_engine.dart';
import 'package:stockfish_chess_engine/stockfish_chess_engine_state.dart';

/// Stockfish из Flutter-плагина как [UciChannel]. Плагин держит движок в
/// своих изолятах и отдаёт вывод целыми строками.
final class PluginChannel implements UciChannel {
  PluginChannel._(this._sf);

  /// Плагин нельзя остановить посреди запуска: нативные изоляты могут
  /// стартовать после dispose(). Дождёмся их перед следующей попыткой.
  static Future<void>? _lateStartupCleanup;

  /// Запустить единственный нативный экземпляр и дождаться готовности.
  static Future<PluginChannel> start({Duration timeout = const Duration(seconds: 10)}) async {
    final cleanup = _lateStartupCleanup;
    if (cleanup != null) await cleanup.timeout(timeout);
    final sf = Stockfish();
    final ready = Completer<void>();
    void listener() {
      if (ready.isCompleted) return;
      switch (sf.state.value) {
        case StockfishState.ready:
          ready.complete();
        case StockfishState.error || StockfishState.disposed:
          ready.completeError(StateError('Stockfish не запустился'));
        case StockfishState.starting:
          break;
      }
    }

    sf.state.addListener(listener);
    listener();
    try {
      await ready.future.timeout(timeout);
      sf.state.removeListener(listener);
      return PluginChannel._(sf);
    } on TimeoutException {
      _lateStartupCleanup = _disposeAfterStartup(sf, ready.future, listener);
      rethrow;
    } catch (_) {
      sf.state.removeListener(listener);
      sf.dispose();
      rethrow;
    }
  }

  static Future<void> _disposeAfterStartup(Stockfish sf, Future<void> ready, VoidCallback listener) async {
    try {
      await ready;
    } catch (_) {
      // На ошибке запуска всё равно освобождаем singleton плагина.
    } finally {
      sf.state.removeListener(listener);
      try {
        sf.dispose();
      } catch (error, stack) {
        FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stack, library: 'chess/engine'));
      } finally {
        _lateStartupCleanup = null;
      }
    }
  }

  final Stockfish _sf;

  @override
  Stream<String> get output => _sf.stdout;

  @override
  void send(String command) {
    if (_sf.state.value == StockfishState.ready) _sf.stdin = command;
  }

  @override
  Future<void> close() async => _sf.dispose();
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

  Future<ChessBot?>? _bot;

  /// Закрытие прошлого движка: плагин допускает один экземпляр, новый
  /// поднимается только после него.
  Future<void> _closing = Future.value();

  /// Не поднялся ли движок — для метрики.
  bool failed = false;

  /// Сколько раз движок перезапускали — для метрики.
  int restarts = 0;

  Future<ChessBot?> _ensure() => _bot ??= () async {
    await _closing;
    UciChannel? channel;
    UciEngine? engine;
    try {
      channel = await _open();
      engine = UciEngine(channel);
      await engine.start().timeout(handshakeLimit);
      failed = false;
      return ChessBot(engine);
    } catch (error, stack) {
      try {
        if (engine != null) {
          await engine.dispose();
        } else {
          await channel?.close();
        }
      } catch (_) {
        // Диагностика относится к исходному сбою запуска.
      }
      failed = true;
      // Следующая попытка — с новой партии ([newGame]).
      FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stack, library: 'chess/engine'));
      return null;
    }
  }();

  /// Закрыть движок (выход из приложения, горячий перезапуск).
  Future<void> close() async {
    final bot = await _bot?.catchError((Object _) => null);
    _bot = null;
    if (bot != null) await bot.engine.dispose().catchError((Object _) {});
  }

  /// Поднять движок заранее — пока игрок смотрит на доску.
  void warmUp() => unawaited(_ensure());

  /// Движок завис или умер: закрываем его, следующий запрос поднимет новый.
  void _restart(ChessBot bot, Object error, StackTrace stack) {
    FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stack, library: 'chess/engine'));
    restarts++;
    _bot = null;
    bot.engine.stop();
    _closing = bot.engine.dispose().catchError((Object _) {});
  }

  Future<T> _ask<T>(Future<T> Function(ChessBot bot) query, T Function() fallback) async {
    final bot = await _ensure();
    if (bot == null) return fallback();
    try {
      return await query(bot).timeout(searchLimit);
    } catch (e, s) {
      _restart(bot, e, s);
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
    if (failed) _bot = null;
    final bot = await _ensure();
    try {
      await bot?.engine.newGame().timeout(searchLimit);
    } catch (e, s) {
      if (bot != null) _restart(bot, e, s);
    }
  }
}

final engineServiceProvider = Provider<EngineService>((ref) {
  final service = EngineService();
  // Плагин держит один экземпляр на процесс: без закрытия горячий
  // перезапуск в разработке упирается в живой старый движок.
  ref.onDispose(() => unawaited(service.close()));
  return service;
});
