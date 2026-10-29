import 'dart:math';

import 'package:dartchess/dartchess.dart';

import 'game.dart';

const Map<Role, int> _value = {
  Role.pawn: 100,
  Role.knight: 300,
  Role.bishop: 310,
  Role.rook: 500,
  Role.queen: 900,
  Role.king: 0,
};

int _material(Position p, Side side) {
  var sum = 0;
  for (final (_, piece) in p.board.pieces) {
    final v = _value[piece.role]!;
    sum += piece.color == side ? v : -v;
  }
  return sum;
}

Iterable<NormalMove> _moves(Position p) sync* {
  for (final MapEntry(key: from, value: dests) in p.legalMoves.entries) {
    for (final to in dests.squares) {
      final piece = p.board.pieceAt(from);
      final promo = piece?.role == Role.pawn && (to.rank == Rank.first || to.rank == Rank.eighth);
      yield NormalMove(from: from, to: to, promotion: promo ? Role.queen : null);
    }
  }
}

/// Быстрый ход без движка — запасной, если Stockfish не ответил вовремя.
/// Мат в один ход — сразу; иначе ход, после которого материал лучше всего
/// с учётом самого неприятного ответа соперника (два полухода). Среди
/// равных — случайный, чтобы бот не повторялся.
NormalMove quickMove(ChessGame game, {Random? random}) {
  final rng = random ?? Random();
  final p = game.position;
  final me = p.turn;
  var best = -1 << 30;
  final bestMoves = <NormalMove>[];
  for (final m in _moves(p)) {
    final after = p.play(m);
    if (after.isCheckmate) return game.parseUci(m.uci) ?? m;
    int score;
    if (after.isStalemate || after.isInsufficientMaterial) {
      score = 0;
    } else {
      // Худший для нас ответ.
      score = 1 << 30;
      for (final r in _moves(after)) {
        final reply = after.play(r);
        final s = reply.isCheckmate ? -100000 : _material(reply, me);
        if (s < score) score = s;
      }
      if (score == 1 << 30) score = _material(after, me);
    }
    if (score > best) {
      best = score;
      bestMoves
        ..clear()
        ..add(m);
    } else if (score == best) {
      bestMoves.add(m);
    }
  }
  if (bestMoves.isEmpty) throw StateError('ходов нет: партия окончена');
  final m = bestMoves[rng.nextInt(bestMoves.length)];
  return game.parseUci(m.uci) ?? m;
}
