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

  /// Запустить движок и дождаться готовности. Плагин допускает только
  /// один экземпляр на процесс — поэтому движок один на всё приложение.
  static Future<PluginChannel> start({Duration timeout = const Duration(seconds: 10)}) async {
    final sf = Stockfish();
    if (sf.state.value != StockfishState.ready) {
      final ready = Completer<void>();
      void listener() {
        final s = sf.state.value;
        if (s == StockfishState.ready && !ready.isCompleted) ready.complete();
        if (s == StockfishState.error && !ready.isCompleted) {
          ready.completeError(StateError('Stockfish не запустился'));
        }
      }

      sf.state.addListener(listener);
      try {
        await ready.future.timeout(timeout);
      } finally {
        sf.state.removeListener(listener);
      }
    }
    return PluginChannel._(sf);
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
  EngineService({Future<UciChannel> Function()? channel, this.searchLimit = const Duration(seconds: 6)})
    : _open = channel ?? PluginChannel.start;

  final Future<UciChannel> Function() _open;

  /// Сколько ждём ответа на поиск, прежде чем считать движок зависшим. Меньше
  /// тайм-аута контроллера: тот получает запасной ход отсюда, а не по своему.
  final Duration searchLimit;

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
    try {
      final engine = UciEngine(await _open());
      await engine.start().timeout(const Duration(seconds: 10));
      failed = false;
      return ChessBot(engine);
    } catch (e, s) {
      failed = true;
      // Следующая попытка — с новой партии ([newGame]).
      FlutterError.reportError(FlutterErrorDetails(exception: e, stack: s, library: 'chess/engine'));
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
