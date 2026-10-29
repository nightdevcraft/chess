import 'dart:math';

import 'package:dartchess/dartchess.dart';

import 'game.dart';
import 'level.dart';
import 'uci.dart';

/// Подсказка: лучший ход и оценка позиции со стороны того, кто ходит.
final class Hint {
  const Hint(this.move, this.score);

  final NormalMove move;
  final UciScore? score;
}

/// Бот поверх UCI-движка: ход по уровню и подсказка в полную силу.
final class ChessBot {
  ChessBot(this.engine, {Random? random}) : _rng = random ?? Random();

  final UciEngine engine;
  final Random _rng;

  /// Ход бота за [level]. Если движок вернул недопустимый ход или ничего —
  /// случайный допустимый ход, чтобы партия не встала.
  Future<NormalMove> chooseMove(ChessGame game, BotLevel level) => chooseWith(game, level.config);

  /// Ход с произвольными параметрами силы — для подбора уровней в `tools/sim`.
  Future<NormalMove> chooseWith(ChessGame game, BotConfig c) async {
    final legal = game.allMoves();
    if (legal.isEmpty) throw StateError('ходов нет: партия окончена');
    if (legal.length == 1) return legal.single;
    if (c.randomRate > 0 && _rng.nextDouble() < c.randomRate) {
      return legal[_rng.nextInt(legal.length)];
    }
    final r = await _search(game, c);
    final m = r.bestMove == null ? null : game.parseUci(r.bestMove!);
    return m ?? legal[_rng.nextInt(legal.length)];
  }

  /// Лучший ход для того, кто ходит, в полную силу. `null` — партия окончена.
  Future<Hint?> hint(ChessGame game, {BotConfig config = kFullStrength}) async {
    if (game.isOver) return null;
    final r = await _search(game, config);
    final m = r.bestMove == null ? null : game.parseUci(r.bestMove!);
    return m == null ? null : Hint(m, r.score);
  }

  Future<UciResult> _search(ChessGame game, BotConfig c) => engine.go(
        fen: game.initialFen,
        moves: game.uciMoves,
        depth: c.depth,
        movetimeMs: c.movetimeMs,
        options: c.uciOptions,
      );
}
