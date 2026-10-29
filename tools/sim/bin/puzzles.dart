import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:args/args.dart';
import 'package:chess_engine/chess_engine.dart' hide File;

/// Генератор задач «найдите лучший ход» для раздела «Задачи».
///
/// Позиции — из партий ботов разной силы (слабый ошибается, и у соперника
/// появляется тактика). Каждую позицию смотрит Stockfish с двумя вариантами;
/// кандидат перепроверяется глубже. Задача годится, только если ход
/// игрока единственный: второй вариант заметно хуже.
///
/// Темы: `mate1`, `mate2`, `mate3` (последний ход — любой мат) и `material`
/// (один ход, выигрывающий материал).
///
/// `dart run bin/puzzles.dart --out ../../apps/chess/assets/content/puzzles.json`
Future<void> main(List<String> argv) async {
  final args = (ArgParser()
        ..addOption('engine', defaultsTo: 'stockfish')
        ..addOption('out', defaultsTo: 'puzzles.json')
        ..addOption('seed', defaultsTo: '7')
        ..addOption('mate1', defaultsTo: '50')
        ..addOption('mate2', defaultsTo: '50')
        ..addOption('mate3', defaultsTo: '30')
        ..addOption('material', defaultsTo: '70')
        ..addOption('games', defaultsTo: '2000', help: 'не больше стольких партий'))
      .parse(argv);
  final quota = {for (final k in ['mate1', 'mate2', 'mate3', 'material']) k: int.parse(args[k] as String)};
  final seed = int.parse(args['seed'] as String);
  final rnd = Random(seed);
  final path = args['engine'] as String;

  final scout = UciEngine(await _Proc.start(path));
  await scout.start();
  final white = ChessBot(UciEngine(await _Proc.start(path)), random: Random(seed + 1));
  final black = ChessBot(UciEngine(await _Proc.start(path)), random: Random(seed + 2));
  await white.engine.start();
  await black.engine.start();

  final found = <String, List<Map<String, Object>>>{for (final k in quota.keys) k: []};
  final seen = <String>{};
  bool full() => quota.entries.every((e) => found[e.key]!.length >= e.value);
  final sw = Stopwatch()..start();
  final maxGames = int.parse(args['games'] as String);

  for (var gameNo = 0; gameNo < maxGames && !full(); gameNo++) {
    // Силы сторон разные: ошибки слабого — материал для задач.
    BotConfig level() => switch (rnd.nextInt(3)) {
          0 => BotLevel.novice.config,
          1 => BotLevel.amateur.config,
          _ => const BotConfig(skill: 5, depth: 6),
        };
    final wl = level();
    final bl = level();
    await white.engine.newGame();
    await black.engine.newGame();
    var g = ChessGame.initial();
    var cooldown = 0;
    while (!g.isOver && g.ply < 200 && !full()) {
      if (g.ply >= 10 && cooldown-- <= 0) {
        final p = await _probe(scout, g, found, quota, seen);
        if (p != null) {
          found[p['theme']! as String]!.add(p);
          seen.add(_key(g.fen));
          cooldown = 8;
          stderr.writeln('[${(sw.elapsedMilliseconds / 1000).round()} с] партия $gameNo: '
              '${quota.keys.map((k) => '$k ${found[k]!.length}/${quota[k]}').join(', ')}');
        }
      }
      final bot = g.turn == Side.white ? white : black;
      g = g.play(await bot.chooseWith(g, g.turn == Side.white ? wl : bl));
    }
  }

  final all = [
    for (final k in ['mate1', 'material', 'mate2', 'mate3']) ...found[k]!.take(quota[k]!),
  ];
  final out = {
    'generator': 'tools/sim/bin/puzzles.dart --seed $seed',
    'engine': scout.name ?? 'stockfish',
    'puzzles': all,
  };
  File(args['out'] as String).writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(out)}\n');
  stdout.writeln('Задач: ${all.length} за ${(sw.elapsedMilliseconds / 1000).round()} с → ${args['out']}');
  await scout.dispose();
  await white.engine.dispose();
  await black.engine.dispose();
}

/// Позиция без счётчиков ходов — для повторов.
String _key(String fen) => fen.split(' ').take(4).join(' ');

/// Мат или почти мат — «выигрыш» по оценке.
const _winning = 250;

Future<Map<String, Object>?> _probe(
  UciEngine e,
  ChessGame g,
  Map<String, List<Map<String, Object>>> found,
  Map<String, int> quota,
  Set<String> seen,
) async {
  if (seen.contains(_key(g.fen))) return null;
  if (g.allMoves().length < 2) return null;
  final quick = await e.go(fen: g.fen, movetimeMs: 80, multiPv: 2);
  if (quick.lines.isEmpty) return null;
  final best = quick.lines.first.score;
  final mate = best.mate;
  String? theme;
  if (mate != null && mate >= 1 && mate <= 3) {
    theme = 'mate$mate';
  } else if (best.cp != null && best.cp! >= _winning && best.cp! <= 1500) {
    theme = 'material';
  }
  if (theme == null || found[theme]!.length >= quota[theme]!) return null;

  // Перепроверка глубже.
  final deep = await e.go(fen: g.fen, depth: 18, multiPv: 2);
  if (deep.lines.isEmpty) return null;
  final b = deep.lines.first;
  final second = deep.lines.length > 1 ? deep.lines[1].score.value : -100000;
  if (theme != 'material') {
    final n = int.parse(theme.substring(4));
    if (b.score.mate != n) return null;
    // Мат в один: годится любой мат. Дальше первый ход должен быть
    // единственным, что матует за [n] ходов (другие могут выигрывать иначе).
    final m2 = deep.lines.length > 1 ? deep.lines[1].score.mate : null;
    if (n > 1 && m2 != null && m2 > 0 && m2 <= n) return null;
    final line = await _mateLine(e, g, b.pv, n);
    if (line == null) return null;
    return _puzzle(g, theme, line, difficulty: n == 1 ? 1 : n);
  }
  // Материал: лучший ход выигрывает, второй — нет; после варианта у игрока
  // действительно больше материала, а не только позиционный перевес.
  final cp = b.score.cp;
  if (cp == null || cp < _winning || second > cp - 200 || second > 120) return null;
  final me = g.turn == Side.white ? 1 : -1;
  var after = g;
  for (final uci in b.pv.take(6)) {
    final m = after.parseUci(uci);
    if (m == null || after.isOver) break;
    after = after.play(m);
  }
  if ((after.materialBalance - g.materialBalance) * me < 2) return null;
  return _puzzle(g, 'material', [b.pv.first], difficulty: 2);
}

/// Вариант мата: ходы игрока и лучшие защиты. Каждый ход игрока, кроме
/// последнего, должен быть единственным, ведущим к мату так же быстро.
Future<List<String>?> _mateLine(UciEngine e, ChessGame start, List<String> pv, int n) async {
  final line = <String>[];
  var g = start;
  for (var i = 0; i < 2 * n - 1; i++) {
    final playerTurn = i.isEven;
    final left = n - i ~/ 2;
    String uci;
    if (playerTurn && i > 0) {
      final r = await e.go(fen: g.fen, depth: 16, multiPv: 2);
      if (r.lines.isEmpty || r.lines.first.score.mate != left) return null;
      final sec = r.lines.length > 1 ? r.lines[1].score.mate : null;
      if (left > 1 && sec != null && sec > 0 && sec <= left) return null;
      uci = r.lines.first.pv.first;
    } else if (!playerTurn) {
      final r = await e.go(fen: g.fen, depth: 16);
      final best = r.bestMove;
      if (best == null) return null;
      uci = best;
    } else {
      uci = pv.first;
    }
    final m = g.parseUci(uci);
    if (m == null || !g.isLegal(m)) return null;
    g = g.play(m);
    line.add(uci);
  }
  if (g.result?.end != GameEnd.checkmate) return null;
  return line;
}

Map<String, Object> _puzzle(ChessGame g, String theme, List<String> line, {required int difficulty}) => {
      'id': 'p${_key(g.fen).hashCode.toUnsigned(32).toRadixString(16).padLeft(8, '0')}',
      'fen': g.fen,
      'line': line,
      'theme': theme,
      'difficulty': difficulty,
    };

final class _Proc implements UciChannel {
  _Proc._(this._p) : output = _p.stdout.transform(utf8.decoder).transform(const LineSplitter());

  static Future<_Proc> start(String path) async => _Proc._(await Process.start(path, const []));

  final Process _p;

  @override
  final Stream<String> output;

  @override
  void send(String command) => _p.stdin.writeln(command);

  @override
  Future<void> close() async {
    await _p.stdin.close();
    await _p.exitCode.timeout(const Duration(seconds: 2), onTimeout: () {
      _p.kill();
      return -1;
    });
  }
}
