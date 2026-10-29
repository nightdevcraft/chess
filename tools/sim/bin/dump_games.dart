import 'dart:convert';
import 'dart:io' show stdout;
import 'dart:math';

import 'package:chess_engine/chess_engine.dart';

/// Случайные партии в JSON по строке — для сверки правил с python-chess.
/// `dart run bin/dump_games.dart 2000 > games.jsonl`
void main(List<String> args) {
  final n = args.isEmpty ? 200 : int.parse(args.first);
  final rng = Random(2026);
  for (var i = 0; i < n; i++) {
    // Каждая пятая партия — с позиции эндшпиля, где чаще 50 ходов и повторы.
    final start = i % 5 == 4 ? '4k3/8/8/8/8/8/4P3/R3K2R w KQ - 0 1' : null;
    var g = ChessGame.fromFen(start);
    final plies = <Map<String, Object?>>[];
    while (!g.isOver && g.ply < 400) {
      final moves = g.allMoves();
      // Половина ходов — взятия, если они есть: партии короче и разнообразнее.
      final captures = moves.where((m) => g.pieceAt(m.to) != null).toList();
      // Иногда «топчемся» конём/королём, чтобы ловить повторения.
      final pool = rng.nextDouble() < 0.5 && captures.isNotEmpty ? captures : moves;
      final m = pool[rng.nextInt(pool.length)];
      plies.add({
        'fen': g.fen,
        'legal': (moves.map((x) => x.uci).toList()..sort()),
        'move': m.uci,
        'king': g.position.board.kingOf(g.turn) == null ? null : g.targetsFrom(g.position.board.kingOf(g.turn)!).map((s) => s.name).toList(),
      });
      g = g.play(m);
      plies.last['san'] = g.sans.last;
    }
    // Сохранение туда и обратно.
    final back = ChessGame.fromJson(jsonDecode(jsonEncode(g.toJson())) as Map<String, Object?>);
    stdout.writeln(jsonEncode({
      'start': start,
      'plies': plies,
      'finalFen': g.fen,
      'result': g.result?.toJson(),
      'roundtrip': back.fen == g.fen && back.sans.join(' ') == g.sans.join(' ') && back.result == g.result,
    }));
  }
}
