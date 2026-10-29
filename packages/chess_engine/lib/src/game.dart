import 'dart:math';

import 'package:dartchess/dartchess.dart';

/// Чем закончилась партия.
enum GameEnd {
  checkmate,
  stalemate,
  insufficientMaterial,

  /// Троекратное повторение позиции — ничья сразу, без заявки.
  threefold,

  /// 50 ходов без взятий и ходов пешкой — ничья сразу, без заявки.
  fiftyMoves,
  resign,
  timeout,
}

/// Итог партии. [winner] == `null` — ничья.
final class GameResult {
  const GameResult(this.end, {this.winner});

  final GameEnd end;
  final Side? winner;

  bool get isDraw => winner == null;

  Map<String, Object?> toJson() => {'end': end.name, 'winner': winner?.name};

  factory GameResult.fromJson(Map<String, Object?> j) => GameResult(
        GameEnd.values.byName(j['end']! as String),
        winner: j['winner'] == null ? null : Side.values.byName(j['winner']! as String),
      );

  @override
  bool operator ==(Object other) =>
      other is GameResult && other.end == end && other.winner == winner;

  @override
  int get hashCode => Object.hash(end, winner);

  @override
  String toString() => 'GameResult(${end.name}, winner: ${winner?.name ?? 'draw'})';
}

/// Партия: стартовая позиция, сыгранные ходы и итог. Неизменяемая: каждый
/// ход даёт новый объект. Ходы хранятся в UCI; рокировка — ход короля на две
/// клетки (`e1g1`), как её пишет Stockfish.
final class ChessGame {
  ChessGame._(this.startFen, this.positions, this.moves, this.sans, this.result, this._keys);

  /// Новая партия с начальной расстановки.
  factory ChessGame.initial() => ChessGame.fromFen(null);

  /// Партия с позиции [fen] (`null` — начальная расстановка). Позиция, где
  /// игра уже окончена (мат, пат), сразу получает итог.
  factory ChessGame.fromFen(String? fen) {
    final Position start =
        fen == null ? Chess.initial : Chess.fromSetup(Setup.parseFen(fen));
    final keys = [_repetitionKey(start)];
    return ChessGame._(fen, [start], const [], const [], _resultAfter(start, keys), keys);
  }

  /// FEN стартовой позиции; `null` — начальная расстановка.
  final String? startFen;

  /// Все позиции партии: `positions[0]` — старт, `positions.last` — текущая.
  final List<Position> positions;

  /// Сыгранные ходы.
  final List<NormalMove> moves;

  /// Те же ходы в SAN (`Nf3`, `O-O`, `exd8=Q#`) — для списка ходов.
  final List<String> sans;

  /// Итог; `null` — партия идёт.
  final GameResult? result;

  /// Ключи повторения для каждой позиции — считаются один раз на ход.
  final List<String> _keys;

  Position get position => positions.last;
  Side get turn => position.turn;
  bool get isOver => result != null;
  bool get isCheck => position.isCheck;
  int get ply => moves.length;
  NormalMove? get lastMove => moves.isEmpty ? null : moves.last;
  String get fen => position.fen;
  String get initialFen => startFen ?? kInitialFEN;
  List<String> get uciMoves => [for (final m in moves) m.uci];

  Piece? pieceAt(Square square) => position.board.pieceAt(square);

  /// Клетки, куда может пойти фигура с [from]. Для короля рокировка — клетка
  /// в двух шагах (g1/c1), а не клетка ладьи.
  Set<Square> targetsFrom(Square from) {
    if (isOver) return const {};
    final dests = position.legalMovesOf(from).squares.toSet();
    final king = position.board.kingOf(turn);
    if (from == king && from.file == File.e) {
      final rank = from.rank;
      final rookA = Square.fromCoords(File.a, rank);
      final rookH = Square.fromCoords(File.h, rank);
      if (dests.remove(rookA)) dests.add(Square.fromCoords(File.c, rank));
      if (dests.remove(rookH)) dests.add(Square.fromCoords(File.g, rank));
    }
    return dests;
  }

  /// Ход с [from] на [to] — превращение пешки: нужно спросить фигуру.
  bool isPromotion(Square from, Square to) {
    final piece = pieceAt(from);
    if (piece == null || piece.role != Role.pawn) return false;
    return to.rank == Rank.first || to.rank == Rank.eighth;
  }

  /// Ход допустим. Пешка на последнюю горизонталь — только с фигурой
  /// превращения: `dartchess` такой ход без фигуры пропускает, а Stockfish
  /// его не примет.
  bool isLegal(NormalMove move) {
    if (isOver || !position.isLegal(move)) return false;
    if (move.promotion == null && isPromotion(move.from, move.to)) return false;
    return true;
  }

  /// Все допустимые ходы; превращения — по одному на каждую фигуру.
  List<NormalMove> allMoves() {
    if (isOver) return const [];
    final out = <NormalMove>[];
    for (final from in position.legalMoves.keys) {
      for (final to in targetsFrom(from)) {
        if (isPromotion(from, to)) {
          for (final r in const [Role.queen, Role.rook, Role.bishop, Role.knight]) {
            out.add(NormalMove(from: from, to: to, promotion: r));
          }
        } else {
          out.add(NormalMove(from: from, to: to));
        }
      }
    }
    return out;
  }

  /// Ход из UCI (`e2e4`, `e7e8q`); `null` — строка не разбирается или ход
  /// недопустим.
  NormalMove? parseUci(String uci) {
    final m = Move.parse(uci);
    if (m is! NormalMove || !isLegal(m)) return null;
    return _canonical(m);
  }

  /// Ход из SAN (`Nf3`, `O-O`); `null` — недопустим.
  NormalMove? parseSan(String san) {
    final m = position.parseSan(san);
    if (m is! NormalMove) return null;
    return _canonical(m);
  }

  /// Сыграть ход. Бросает [ArgumentError], если ход недопустим или партия
  /// окончена.
  ChessGame play(NormalMove move) {
    if (!isLegal(move)) {
      throw ArgumentError.value(move.uci, 'move', 'недопустимый ход в $fen');
    }
    final canonical = _canonical(move);
    final (next, san) = position.makeSan(canonical);
    final keys = [..._keys, _repetitionKey(next)];
    return ChessGame._(
      startFen,
      [...positions, next],
      [...moves, canonical],
      [...sans, san],
      _resultAfter(next, keys),
      keys,
    );
  }

  ChessGame playUci(String uci) {
    final m = parseUci(uci);
    if (m == null) throw ArgumentError.value(uci, 'uci', 'недопустимый ход в $fen');
    return play(m);
  }

  ChessGame playSan(String san) {
    final m = parseSan(san);
    if (m == null) throw ArgumentError.value(san, 'san', 'недопустимый ход в $fen');
    return play(m);
  }

  /// Отменить [plies] последних полуходов (против ИИ — обычно два: его и
  /// свой). Итог снимается.
  ChessGame undo([int plies = 1]) {
    final n = plies.clamp(0, moves.length);
    if (n == 0 && result == null) return this;
    final keep = moves.length - n;
    final kept = positions.sublist(0, keep + 1);
    final keys = _keys.sublist(0, keep + 1);
    return ChessGame._(
      startFen,
      kept,
      moves.sublist(0, keep),
      sans.sublist(0, keep),
      _resultAfter(kept.last, keys),
      keys,
    );
  }

  /// Сдача или время: итог ставится снаружи.
  ChessGame finish(GameResult r) =>
      isOver ? this : ChessGame._(startFen, positions, moves, sans, r, _keys);

  /// Фигуры стороны [side], взятые соперником за партию, от дешёвых к
  /// дорогим. Считается по ходам: взятый ферзь из превращённой пешки —
  /// ферзь, а превращение без взятий ничего не добавляет.
  List<Role> lostBy(Side side) {
    final out = <Role>[];
    for (var i = 0; i < moves.length; i++) {
      final before = positions[i];
      final m = moves[i];
      var taken = before.board.pieceAt(m.to);
      final mover = before.board.pieceAt(m.from);
      if (taken == null && mover?.role == Role.pawn && m.from.file != m.to.file) {
        // Взятие на проходе: пешка стоит рядом с клеткой хода.
        taken = before.board.pieceAt(Square.fromCoords(m.to.file, m.from.rank));
      }
      if (taken != null && taken.color == side) out.add(taken.role);
    }
    const order = [Role.pawn, Role.knight, Role.bishop, Role.rook, Role.queen];
    out.sort((a, b) => order.indexOf(a).compareTo(order.indexOf(b)));
    return out;
  }

  /// Перевес в материале у белых (пешка 1, лёгкая 3, ладья 5, ферзь 9).
  int get materialBalance {
    const value = {Role.pawn: 1, Role.knight: 3, Role.bishop: 3, Role.rook: 5, Role.queen: 9};
    var sum = 0;
    for (final e in value.entries) {
      sum += e.value *
          (position.board.piecesOf(Side.white, e.key).size -
              position.board.piecesOf(Side.black, e.key).size);
    }
    return sum;
  }

  Map<String, Object?> toJson() => {
        if (startFen != null) 'fen': startFen,
        'moves': uciMoves,
        if (result != null) 'result': result!.toJson(),
      };

  /// Восстановить партию. Битые данные (недопустимый ход) — партия
  /// обрывается на последнем допустимом ходе.
  factory ChessGame.fromJson(Map<String, Object?> j) {
    var g = ChessGame.fromFen(j['fen'] as String?);
    final list = j['moves'];
    if (list is List) {
      for (final u in list) {
        if (u is! String) break;
        final m = g.parseUci(u);
        if (m == null) break;
        g = g.play(m);
      }
    }
    final r = j['result'];
    if (!g.isOver && r is Map<String, Object?>) g = g.finish(GameResult.fromJson(r));
    return g;
  }

  /// Ход в той записи, которую понимает `dartchess` (рокировка — король на
  /// ладью), сохраняется в обычной (король на две клетки).
  NormalMove _canonical(NormalMove m) {
    final piece = pieceAt(m.from);
    if (piece?.role == Role.king && m.from.file == File.e) {
      final rank = m.from.rank;
      if (m.to == Square.fromCoords(File.h, rank) && piece!.color == turn) {
        final rook = pieceAt(m.to);
        if (rook?.role == Role.rook && rook!.color == turn) {
          return NormalMove(from: m.from, to: Square.fromCoords(File.g, rank));
        }
      }
      if (m.to == Square.fromCoords(File.a, rank) && piece!.color == turn) {
        final rook = pieceAt(m.to);
        if (rook?.role == Role.rook && rook!.color == turn) {
          return NormalMove(from: m.from, to: Square.fromCoords(File.c, rank));
        }
      }
    }
    return m;
  }

  /// Взятие или ход пешкой: повторить позиции до него уже нельзя.
  int get pliesSinceIrreversible => position.halfmoves;

  static GameResult? _resultAfter(Position p, List<String> keys) {
    if (p.isCheckmate) return GameResult(GameEnd.checkmate, winner: p.turn.opposite);
    if (p.isStalemate) return const GameResult(GameEnd.stalemate);
    if (p.isInsufficientMaterial) return const GameResult(GameEnd.insufficientMaterial);
    if (p.halfmoves >= 100) return const GameResult(GameEnd.fiftyMoves);
    // Повториться могут только позиции после последнего взятия или хода
    // пешкой: смотрим назад не дальше счётчика полуходов.
    final key = keys.last;
    var seen = 0;
    final from = max(0, keys.length - 1 - p.halfmoves);
    for (var i = from; i < keys.length; i++) {
      if (keys[i] == key) seen++;
    }
    if (seen >= 3) return const GameResult(GameEnd.threefold);
    return null;
  }

  /// Позиция для повторения: расстановка, очередь хода, рокировки и взятие
  /// на проходе — первые четыре поля FEN, без счётчиков.
  static String _repetitionKey(Position p) => p.fen.split(' ').take(4).join(' ');
}
