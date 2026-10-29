import 'dart:async';
import 'dart:convert';
import 'dart:io' show Process, exit, stderr, stdout;
import 'dart:math';

import 'package:args/args.dart';
import 'package:chess_engine/chess_engine.dart';

/// Stockfish как системный процесс (`brew install stockfish`).
final class ProcessChannel implements UciChannel {
  ProcessChannel._(this._p)
      : output = _p.stdout.transform(utf8.decoder).transform(const LineSplitter());

  static Future<ProcessChannel> start(String path) async =>
      ProcessChannel._(await Process.start(path, const []));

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

Future<ChessBot> _bot(String path, int seed) async {
  final e = UciEngine(await ProcessChannel.start(path));
  await e.start();
  return ChessBot(e, random: Random(seed));
}

/// Одна партия: [white] играет за [wl], [black] — за [bl]. Возвращает итог;
/// 300 полуходов без итога — `null`: в зачёт идёт ничьей, в отчёте —
/// отдельно («cap»), чтобы не путать с правилом 50 ходов.
Future<GameResult?> playGame(ChessBot white, BotConfig wl, ChessBot black, BotConfig bl) async {
  await white.engine.newGame();
  await black.engine.newGame();
  var g = ChessGame.initial();
  while (!g.isOver && g.ply < 300) {
    final white2move = g.turn == Side.white;
    final m = await (white2move ? white : black).chooseWith(g, white2move ? wl : bl);
    g = g.play(m);
  }
  return g.result;
}

/// Разница в Эло по доле очков.
double eloDiff(double score) {
  final s = score.clamp(0.01, 0.99);
  return -400 * log(1 / s - 1) / ln10;
}

/// 95% доверительный интервал Уилсона для доли [p] из [n].
(double, double) wilson(double p, int n) {
  const z = 1.96;
  final d = 1 + z * z / n;
  final c = (p + z * z / (2 * n)) / d;
  final h = z * sqrt(p * (1 - p) / n + z * z / (4 * n * n)) / d;
  return (c - h, c + h);
}

/// Параметры уровня из строки `skill,depth,movetime,elo,random` (пусто — как в
/// уровне): `--novice 0,1,,,0.1`.
BotConfig parseConfig(String? spec, BotConfig base) {
  if (spec == null || spec.isEmpty) return base;
  final p = spec.split(',');
  String? at(int i) => i < p.length && p[i].isNotEmpty ? p[i] : null;
  return BotConfig(
    skill: int.tryParse(at(0) ?? '') ?? base.skill,
    depth: at(1) == null ? base.depth : int.parse(at(1)!),
    movetimeMs: at(2) == null ? base.movetimeMs : int.parse(at(2)!),
    elo: at(3) == null ? base.elo : int.parse(at(3)!),
    randomRate: double.tryParse(at(4) ?? '') ?? base.randomRate,
  );
}

Future<void> ladder(String path, int n, {String pairs = 'an,ma', Map<BotLevel, BotConfig> configs = const {}}) async {
  final a = await _bot(path, 1);
  final b = await _bot(path, 2);
  stdout.writeln('Движок: ${a.engine.name}. Партий на пару: $n.');
  BotConfig cfg(BotLevel l) => configs[l] ?? l.config;
  const byKey = {'a': BotLevel.amateur, 'n': BotLevel.novice, 'm': BotLevel.master};
  for (final key in pairs.split(',')) {
    final strong = byKey[key[0]]!;
    final weak = byKey[key[1]]!;
    var points = 0.0;
    var wins = 0;
    var losses = 0;
    final ends = <String, int>{};
    final sw = Stopwatch()..start();
    for (var i = 0; i < n; i++) {
      // Цвета по очереди: сильный то белыми, то чёрными.
      final strongWhite = i.isEven;
      final r = strongWhite
          ? await playGame(a, cfg(strong), b, cfg(weak))
          : await playGame(b, cfg(weak), a, cfg(strong));
      final strongSide = strongWhite ? Side.white : Side.black;
      final draw = r == null || r.isDraw;
      points += draw ? 0.5 : (r.winner == strongSide ? 1 : 0);
      if (!draw) r.winner == strongSide ? wins++ : losses++;
      ends.update(r?.end.name ?? 'cap', (v) => v + 1, ifAbsent: () => 1);
    }
    final score = points / n;
    final (lo, hi) = wilson(score, n);
    String pct(double x) => '${(x * 100).toStringAsFixed(1)}%';
    stdout.writeln(
      '${strong.name} против ${weak.name}: ${pct(score)} [${pct(lo)}–${pct(hi)}] '
      '(+$wins −$losses =${n - wins - losses}; Эло ${eloDiff(score).round()} '
      '[${eloDiff(lo).round()}…${eloDiff(hi).round()}], по уровням +${(strong.rating - weak.rating).round()}) '
      '${ends.entries.map((e) => '${e.key} ${e.value}').join(', ')} '
      '[${(sw.elapsedMilliseconds / 1000).toStringAsFixed(1)} с]',
    );
  }
  await a.engine.dispose();
  await b.engine.dispose();
}

/// Время ответа бота по уровням на одной и той же позиции.
Future<void> bench(String path, int n) async {
  final bot = await _bot(path, 3);
  final g = ChessGame.initial().playUci('e2e4').playUci('e7e5').playUci('g1f3');
  for (final level in [...BotLevel.values, null]) {
    final sw = Stopwatch()..start();
    for (var i = 0; i < n; i++) {
      if (level == null) {
        await bot.hint(g);
      } else {
        await bot.chooseMove(g, level);
      }
    }
    final ms = sw.elapsedMilliseconds / n;
    stdout.writeln('${level?.name ?? 'подсказка'}: ${ms.toStringAsFixed(0)} мс на ход');
  }
  await bot.engine.dispose();
}

Future<void> main(List<String> argv) async {
  final parser = ArgParser()
    ..addOption('engine', defaultsTo: 'stockfish', help: 'путь к Stockfish')
    ..addOption('n', abbr: 'n', defaultsTo: '20', help: 'партий на пару / замеров')
    ..addOption('pairs', defaultsTo: 'an,ma', help: 'пары уровней: an — Любитель/Новичок, ma, mn')
    ..addOption('novice', help: 'skill,depth,movetime,elo,random')
    ..addOption('amateur', help: 'skill,depth,movetime,elo,random')
    ..addOption('master', help: 'skill,depth,movetime,elo,random');
  final ArgResults args;
  try {
    args = parser.parse(argv);
  } on FormatException catch (e) {
    stderr.writeln(e.message);
    exit(64);
  }
  final cmd = args.rest.isEmpty ? '' : args.rest.first;
  final path = args['engine'] as String;
  final n = int.parse(args['n'] as String);
  switch (cmd) {
    case 'ladder':
      await ladder(path, n, pairs: args['pairs'] as String, configs: {
        for (final l in BotLevel.values)
          if (args[l.name] != null) l: parseConfig(args[l.name] as String?, l.config),
      });
    case 'bench':
      await bench(path, n);
    default:
      stderr.writeln('Команды: ladder, bench\n${parser.usage}');
      exit(64);
  }
}
