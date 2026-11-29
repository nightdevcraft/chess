import 'dart:async';
import 'dart:collection';

/// Канал к UCI-движку: строки туда и обратно. В приложении — Flutter-плагин
/// Stockfish, в `tools/sim` — системный процесс, в тестах — заглушка.
abstract interface class UciChannel {
  /// Вывод движка целыми строками: событие — одна строка или несколько,
  /// разделённых `\n`, но не обрывок строки.
  Stream<String> get output;

  void send(String command);

  Future<void> close();
}

/// Оценка позиции со стороны того, кто ходит.
final class UciScore {
  const UciScore.cp(int this.cp) : mate = null;
  const UciScore.mate(int this.mate) : cp = null;

  /// Сантипешки.
  final int? cp;

  /// Мат через столько ходов; отрицательное — мат нам.
  final int? mate;

  /// Одним числом для сравнения: мат — ±(100000 − ходов до мата).
  int get value {
    final m = mate;
    if (m == null) return cp!;
    return m > 0 ? 100000 - m : -100000 - m;
  }

  @override
  String toString() => mate != null ? 'mate $mate' : 'cp $cp';
}

/// Строка `info` с вариантом.
final class UciLine {
  const UciLine({required this.multipv, required this.depth, required this.score, required this.pv});

  final int multipv;
  final int depth;
  final UciScore score;

  /// Вариант в UCI, первый ход — кандидат.
  final List<String> pv;

  /// Разобрать строку `info …`. `null` — в строке нет оценки или варианта
  /// (служебные `info string`, `info currmove`).
  static UciLine? parse(String line) {
    final t = line.trim().split(RegExp(r'\s+'));
    if (t.isEmpty || t.first != 'info') return null;
    var multipv = 1;
    int? depth;
    UciScore? score;
    var pv = const <String>[];
    for (var i = 1; i < t.length; i++) {
      switch (t[i]) {
        case 'multipv' when i + 1 < t.length:
          multipv = int.tryParse(t[++i]) ?? 1;
        case 'depth' when i + 1 < t.length:
          depth = int.tryParse(t[++i]);
        case 'score' when i + 2 < t.length:
          final kind = t[++i];
          final v = int.tryParse(t[++i]);
          if (v != null) score = kind == 'mate' ? UciScore.mate(v) : UciScore.cp(v);
          // `lowerbound` / `upperbound` после оценки пропускаем.
          if (i + 1 < t.length && (t[i + 1] == 'lowerbound' || t[i + 1] == 'upperbound')) i++;
        case 'pv':
          pv = t.sublist(i + 1);
          i = t.length;
        case 'string':
          return null;
      }
    }
    if (depth == null || score == null || pv.isEmpty) return null;
    return UciLine(multipv: multipv, depth: depth, score: score, pv: pv);
  }
}

/// Итог поиска.
final class UciResult {
  const UciResult({required this.bestMove, required this.lines});

  /// Лучший ход в UCI; `null` — ходов нет (`bestmove (none)`).
  final String? bestMove;

  /// Последние варианты по номеру `multipv`, лучший первым.
  final List<UciLine> lines;

  UciScore? get score => lines.isEmpty ? null : lines.first.score;
}

/// Клиент UCI-движка. Команды выполняются строго по очереди: следующий
/// поиск не начнётся, пока не закончился предыдущий.
final class UciEngine {
  UciEngine(this._channel) {
    _sub = _channel.output.listen(
      _onOutput,
      // Движок умер (процесс завершился, изолят плагина упал): все, кто ждёт
      // ответа, получают ошибку, а не висят вечно.
      onDone: () => _failPending(StateError('движок завершился')),
      onError: (Object e) => _failPending(e),
    );
  }

  final UciChannel _channel;
  late final StreamSubscription<String> _sub;
  Future<void> _tail = Future.value();

  Completer<void>? _uciOk;
  Completer<void>? _readyOk;
  _Search? _search;
  bool _disposed = false;
  Future<void>? _disposing;

  /// `id name` из ответа движка.
  String? name;

  /// Отправленные команды — для отладки и тестов.
  final List<String> sent = [];

  /// Рукопожатие: `uci` → `uciok`, `isready` → `readyok`.
  Future<void> start() => _serial(() async {
        final response = _uciOk = Completer<void>();
        _send('uci');
        await response.future;
        await _isReady();
      });

  /// Новая партия: движок сбрасывает хэш.
  Future<void> newGame() => _serial(() async {
        _send('ucinewgame');
        await _isReady();
      });

  /// Поиск лучшего хода в позиции [fen] после ходов [moves].
  Future<UciResult> go({
    required String fen,
    List<String> moves = const [],
    int? depth,
    int? movetimeMs,
    int multiPv = 1,
    Map<String, Object> options = const {},
  }) {
    assert(depth != null || movetimeMs != null, 'бесконечный поиск не нужен');
    return _serial(() async {
      for (final e in {...options, 'MultiPV': multiPv}.entries) {
        _send('setoption name ${e.key} value ${e.value}');
      }
      await _isReady();
      _send(moves.isEmpty ? 'position fen $fen' : 'position fen $fen moves ${moves.join(' ')}');
      final search = _search = _Search();
      _send([
        'go',
        if (depth != null) 'depth $depth',
        if (movetimeMs != null) 'movetime $movetimeMs',
      ].join(' '));
      return search.done.future;
    });
  }

  /// Движок больше не отвечает: закрыт или завершился сам.
  bool get isDead => _disposed;

  /// Прервать текущий поиск: он закончится `bestmove` с тем, что успел.
  void stop() {
    if (_search != null) _send('stop');
  }

  Future<void> dispose() => _disposing ??= _dispose();

  Future<void> _dispose() async {
    try {
      if (!_disposed) _send('quit');
    } catch (_) {
      // Канал уже мёртв — закрываем как есть.
    }
    _failPending(StateError('движок закрыт'));
    await _sub.cancel();
    try {
      await _channel.close();
    } catch (_) {}
  }

  /// Все ожидания — рукопожатие, `readyok`, поиск — завершаются ошибкой.
  void _failPending(Object error) {
    _disposed = true;
    for (final c in [_uciOk, _readyOk]) {
      if (c != null && !c.isCompleted) c.completeError(error);
    }
    _uciOk = null;
    _readyOk = null;
    final s = _search;
    _search = null;
    if (s != null && !s.done.isCompleted) s.done.completeError(error);
  }

  Future<T> _serial<T>(Future<T> Function() task) {
    if (_disposed) return Future.error(StateError('движок закрыт'));
    // Задача из очереди не стартует на уже закрытом движке.
    final run = _tail.then((_) => _disposed ? Future<T>.error(StateError('движок закрыт')) : task());
    _tail = run.then<void>((_) {}, onError: (Object _) {});
    return run;
  }

  Future<void> _isReady() {
    final c = _readyOk = Completer<void>();
    _send('isready');
    return c.future;
  }

  void _send(String command) {
    sent.add(command);
    _channel.send(command);
  }

  void _onOutput(String chunk) {
    for (final raw in chunk.split('\n')) {
      _onLine(raw.trim());
    }
  }

  void _onLine(String line) {
    if (line.isEmpty) return;
    if (line == 'uciok') {
      _uciOk?.complete();
      _uciOk = null;
    } else if (line == 'readyok') {
      _readyOk?.complete();
      _readyOk = null;
    } else if (line.startsWith('id name ')) {
      name = line.substring(8);
    } else if (line.startsWith('info ')) {
      final l = UciLine.parse(line);
      if (l != null) _search?.lines[l.multipv] = l;
    } else if (line.startsWith('bestmove')) {
      final s = _search;
      _search = null;
      if (s == null) return;
      final t = line.split(RegExp(r'\s+'));
      final best = t.length > 1 && t[1] != '(none)' ? t[1] : null;
      s.done.complete(UciResult(bestMove: best, lines: s.lines.values.toList()));
    }
  }
}

final class _Search {
  final Completer<UciResult> done = Completer<UciResult>();
  final SplayTreeMap<int, UciLine> lines = SplayTreeMap<int, UciLine>();
}
