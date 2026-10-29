"""Сверка правил ChessGame с python-chess: допустимые ходы, SAN, FEN, итоги, рокировка, сохранение."""
import json, sys, collections
import chess

path = sys.argv[1]
stats = collections.Counter()
bad = collections.defaultdict(list)

def note(kind, msg):
    stats['bad_' + kind] += 1
    if len(bad[kind]) < 5:
        bad[kind].append(msg)

for line in open(path):
    g = json.loads(line)
    board = chess.Board(g['start']) if g['start'] else chess.Board()
    for p in g['plies']:
        stats['positions'] += 1
        # FEN: наш fen — dartchess, ep-клетка только при легальном взятии (как в python-chess по умолчанию).
        if p['fen'] != board.fen():
            note('fen', f"{p['fen']} != {board.fen()}")
        legal = sorted(m.uci() for m in board.legal_moves)
        if legal != p['legal']:
            note('legal', f"{board.fen()}: лишние {sorted(set(p['legal'])-set(legal))} нет {sorted(set(legal)-set(p['legal']))}")
        k = board.king(board.turn)
        if p['king'] is not None:
            ours = sorted(p['king'])
            theirs = sorted({chess.square_name(m.to_square) for m in board.legal_moves if m.from_square == k})
            if ours != theirs:
                note('king_targets', f"{board.fen()}: {ours} vs {theirs}")
        mv = chess.Move.from_uci(p['move'])
        san = board.san(mv)
        if san != p['san']:
            note('san', f"{board.fen()} {p['move']}: {p['san']} vs {san}")
        board.push(mv)
    stats['games'] += 1
    if g['finalFen'] != board.fen():
        note('final_fen', g['finalFen'])
    # Итог. Мы засчитываем повторение и 50 ходов сразу (без заявки).
    if board.is_checkmate():
        want = {'end': 'checkmate', 'winner': 'white' if board.turn == chess.BLACK else 'black'}
    elif board.is_stalemate():
        want = {'end': 'stalemate', 'winner': None}
    elif board.is_insufficient_material():
        want = {'end': 'insufficientMaterial', 'winner': None}
    elif board.halfmove_clock >= 100:
        want = {'end': 'fiftyMoves', 'winner': None}
    elif board.is_repetition(3):
        want = {'end': 'threefold', 'winner': None}
    else:
        want = None
    if want != g['result']:
        note('result', f"{board.fen()}: ours {g['result']} want {want} (plies {len(g['plies'])})")
    stats['end_' + (want['end'] if want else 'none')] += 1
    if not g['roundtrip']:
        note('roundtrip', board.fen())

print(dict(stats))
for k, v in bad.items():
    print('==', k)
    for m in v:
        print('  ', m)
