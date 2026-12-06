import 'dart:async';
import 'dart:convert';

import 'package:chess/app/nav/app_nav.dart';
import 'package:chess/app/nav/app_route.dart';
import 'package:chess/app/nav/duo_frame.dart';
import 'package:chess/app/theme.dart';
import 'package:chess/app/widgets.dart';
import 'package:chess/core/ads/ad_banner.dart';
import 'package:chess/core/feedback/feedback.dart';
import 'package:chess/core/settings/core_settings.dart';
import 'package:chess/features/board/board_layout.dart';
import 'package:chess/features/board/board_scene.dart';
import 'package:chess/features/board/board_theme.dart';
import 'package:chess/features/board/board_view.dart';
import 'package:chess/features/game/game_screen.dart' show MatchNoticeText, PromotionPicker;
import 'package:chess/features/game/match_controller.dart';
import 'package:chess/features/game/match_state.dart';
import 'package:chess/features/progress/progress_provider.dart';
import 'package:chess/features/progress/sticker_image.dart';
import 'package:chess/features/progress/styles_catalog.dart';
import 'package:chess/features/settings/game_settings.dart';
import 'package:chess/l10n/l10n.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Задача «найдите лучший ход». Сгенерирована `tools/sim/bin/puzzles.dart`:
/// позиция, где ход за игроком, и вариант решения — ходы игрока и лучшие
/// ответы соперника по очереди.
final class Puzzle {
  const Puzzle({
    required this.id,
    required this.fen,
    required this.line,
    required this.theme,
    required this.difficulty,
  });

  final String id;
  final String fen;
  final List<String> line;

  /// `mate1`, `mate2`, `mate3`, `material`.
  final String theme;
  final int difficulty;

  bool get isMate => RegExp(r'^mate\d$').hasMatch(theme);

  /// Играет та сторона, чей ход в позиции.
  Side get side => ChessGame.fromFen(fen).turn;

  static Puzzle? fromJson(Object? j) {
    try {
      final m = (j! as Map).cast<String, Object?>();
      final p = Puzzle(
        id: m['id']! as String,
        fen: m['fen']! as String,
        line: (m['line']! as List).cast<String>(),
        theme: m['theme'] as String? ?? 'material',
        difficulty: (m['difficulty'] as num?)?.toInt() ?? 2,
      );
      return p.isValid ? p : null;
    } catch (_) {
      return null;
    }
  }

  /// Позиция читается, и весь вариант проигрывается по правилам.
  bool get isValid {
    if (line.isEmpty || line.length.isEven) return false;
    try {
      var g = ChessGame.fromFen(fen);
      for (final uci in line) {
        final m = g.parseUci(uci);
        if (m == null || !g.isLegal(m)) return false;
        g = g.play(m);
      }
      return !isMate || g.result?.end == GameEnd.checkmate;
    } catch (_) {
      return false;
    }
  }
}

/// Название темы задачи на языке интерфейса.
String puzzleThemeName(BuildContext context, String theme) {
  final l = context.l10n;
  return switch (theme) {
    'mate1' => l.puzzlesThemeMate1,
    'mate2' => l.puzzlesThemeMate2,
    'mate3' => l.puzzlesThemeMate3,
    _ => l.puzzlesThemeMaterial,
  };
}

final puzzlesProvider = FutureProvider<List<Puzzle>>((ref) async {
  try {
    final raw = await rootBundle.loadString('assets/content/puzzles.json');
    final j = jsonDecode(raw) as Map;
    return [
      for (final p in (j['puzzles'] as List? ?? const []))
        if (Puzzle.fromJson(p) case final Puzzle puzzle) puzzle,
    ];
  } catch (_) {
    return const [];
  }
});

class PuzzlesScreen extends ConsumerWidget {
  const PuzzlesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = BoardThemeScope.of(context);
    final solved = ref.watch(progressProvider.select((p) => p.puzzlesSolved));
    final puzzles = ref.watch(puzzlesProvider);
    return Scaffold(
      // Баннер только на списках, где не играют.
      bottomNavigationBar: const AdBanner(placement: 'puzzles'),
      appBar: AppBar(title: Text(context.l10n.puzzlesTitle), leading: shellLeading(context)),
      body: puzzles.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const SizedBox.shrink(),
        data: (list) {
          if (list.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox.square(dimension: 120, child: StickerImage(collectionItem('sticker.01_hi')!)),
                    const SizedBox(height: 12),
                    Text(
                      context.l10n.puzzlesEmpty,
                      textAlign: TextAlign.center,
                      style: body(15, color: t.textMuted),
                    ),
                  ],
                ),
              ),
            );
          }
          final wide = MediaQuery.sizeOf(context).width >= 760;
          return GridView.builder(
            padding: wide ? EdgeInsets.fromLTRB(28, 8, 28, DuoLayout.scrollEnd(context, 24)) : EdgeInsets.fromLTRB(16, 8, 16, DuoLayout.scrollEnd(context, 24)),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 76,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
            ),
            itemCount: list.length,
            itemBuilder: (context, i) {
              final p = list[i];
              final done = solved.contains(p.id);
              return Material(
                color: done ? t.accentText.withValues(alpha: 0.25) : t.surface,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => navOf(context).push(PuzzleRoute(i)),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('${i + 1}', style: body(17, weight: 800, color: t.text)),
                      DifficultyStars(p.difficulty, size: 11),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// Задача по номеру — для маршрута: список задач грузится из ассетов.
class PuzzleByIndex extends ConsumerWidget {
  const PuzzleByIndex({super.key, required this.index});

  final int index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(puzzlesProvider).value;
    if (list == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (index < 0 || index >= list.length) return Scaffold(appBar: AppBar());
    return PuzzleScreen(puzzles: list, index: index);
  }
}

class PuzzleScreen extends ConsumerStatefulWidget {
  const PuzzleScreen({super.key, required this.puzzles, required this.index});

  final List<Puzzle> puzzles;
  final int index;

  @override
  ConsumerState<PuzzleScreen> createState() => _PuzzleScreenState();
}

enum _Outcome { playing, good, solved, wrong }

class _PuzzleScreenState extends ConsumerState<PuzzleScreen> {
  late MatchController _c;
  _Outcome _outcome = _Outcome.playing;

  /// Номер ожидаемого хода игрока в варианте (0, 2, 4…).
  int _k = 0;

  /// Позиция до хода игрока — на ней показываем верный ход.
  late ChessGame _before;

  Puzzle get p => widget.puzzles[widget.index];

  @override
  void initState() {
    super.initState();
    _start();
  }

  MatchTimings get _timings => MatchTimings(reduceMotion: ref.read(coreSettingsProvider).reduceMotion);

  void _start() {
    _k = 0;
    _outcome = _Outcome.playing;
    _before = ChessGame.fromFen(p.fen);
    _attach(MatchController.fromPosition(fen: p.fen, level: BotLevel.master, timings: _timings, onHumanPlay: _check));
  }

  void _attach(MatchController c) {
    _c = c;
    c.addListener(_rebuild);
    unawaited(c.start());
  }

  void _rebuild() {
    if (!mounted) return;
    // Соперник ответил — снова ход игрока: запоминаем позицию до его хода.
    if (_c.value.phase == MatchPhase.humanMove && _outcome == _Outcome.good) {
      _before = _c.game;
      _outcome = _Outcome.playing;
    }
    setState(() {});
  }

  void _check(NormalMove move) {
    final expected = p.line[_k];
    final last = _k == p.line.length - 1;
    final after = _c.game;
    // Последний ход задачи на мат — любой мат; иначе — ход из решения.
    final ok = move.uci == expected || (last && p.isMate && after.result?.end == GameEnd.checkmate);
    final fb = ref.read(gameFeedbackProvider);
    if (!ok) {
      fb.undo();
      setState(() => _outcome = _Outcome.wrong);
      return;
    }
    if (last) {
      ref.read(progressProvider.notifier).solvePuzzle(p.id);
      fb.unlock();
      setState(() => _outcome = _Outcome.solved);
      return;
    }
    // Верный промежуточный ход: соперник отвечает по решению.
    fb.place();
    final reply = p.line[_k + 1];
    _k += 2;
    final old = _c;
    old.removeListener(_rebuild);
    setState(() => _outcome = _Outcome.good);
    _attach(
      MatchController.fromPosition(
        fen: after.fen,
        level: BotLevel.master,
        human: p.side,
        bot: (g, _) async => g.parseUci(reply) ?? quickMove(g),
        timings: _timings,
        onHumanPlay: _check,
      ),
    );
    // Старый контроллер закрываем после кадра: доска ещё может его читать.
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  void _show() {
    ref.read(gameFeedbackProvider).undo();
    setState(() => _outcome = _Outcome.wrong);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _retry() {
    _c.removeListener(_rebuild);
    _c.dispose();
    setState(_start);
  }

  void _next() {
    if (widget.index + 1 >= widget.puzzles.length) {
      navOf(context).pop();
      return;
    }
    navOf(context).replace(PuzzleRoute(widget.index + 1));
  }

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    final st = _c.value;
    final coordinates = ref.watch(gameSettingsProvider.select((s) => s.coordinates));
    final answer = _before.parseUci(p.line[_k]);
    final scene = _outcome == _Outcome.wrong
        ? BoardScene(
            position: _before.position,
            human: p.side,
            hint: answer == null ? null : (answer.from, answer.to),
            check: _before.isCheck ? _before.position.board.kingOf(_before.turn) : null,
          )
        : st.scene;
    final l = context.l10n;
    final themeName = puzzleThemeName(context, p.theme);
    final text = switch (_outcome) {
      _Outcome.playing =>
        st.notice?.text(context) ?? (p.side == Side.white ? l.puzzlesWhiteToMove : l.puzzlesBlackToMove),
      _Outcome.good => l.puzzlesGood,
      _Outcome.solved => l.puzzlesSolved,
      _Outcome.wrong => l.puzzlesWrong,
    };
    return Scaffold(
      appBar: AppBar(title: Text(l.puzzlesPuzzleN(widget.index + 1))),
      body: SafeArea(
        child: BoardWithPanel(
          board: (_) => Stack(
            children: [
              Positioned.fill(
                // Задачи и обучение — всегда классические фигуры: персонажи
                // армии мешают учиться узнавать фигуры.
                child: BoardView(
                  scene: scene,
                  theme: t.classic,
                  coordinates: coordinates,
                  interactive: _outcome == _Outcome.playing && st.phase == MatchPhase.humanMove && st.promotion == null,
                  onTapSquare: _c.tapSquare,
                  onDrop: _c.drop,
                  preview: _c.previewFrom,
                  dragAssist: ref.watch(gameSettingsProvider.select((g) => g.dragAssist)),
                ),
              ),
              if (st.promotion != null && _outcome == _Outcome.playing)
                Positioned.fill(
                  child: PromotionPicker(side: p.side, onPick: _c.choosePromotion, classic: true),
                ),
            ],
          ),
          info: (_) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        // На узком экране длинная тема («Выигрыш материала») ужимается.
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: t.accentText.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              themeName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: body(13, weight: 800, color: t.accentText),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        DifficultyStars(p.difficulty, size: 16),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(l.puzzlesCounter(widget.index + 1, widget.puzzles.length), style: body(13, color: t.textMuted)),
                ],
              ),
              const SizedBox(height: 10),
              // Карточка занимает всю область текста: её размер не зависит
              // от длины сообщения.
              Expanded(
                child: Panel(
                  child: Text(text, style: body(15, color: t.text).copyWith(height: 1.4)),
                ),
              ),
            ],
          ),
          actions: switch (_outcome) {
            _Outcome.playing || _Outcome.good => OutlinedButton(
              onPressed: _outcome == _Outcome.playing ? _show : null,
              child: Text(l.puzzlesShow),
            ),
            _Outcome.solved => FilledButton(onPressed: _next, child: Text(l.puzzlesNext)),
            _Outcome.wrong => Row(
              children: [
                Expanded(
                  child: OutlinedButton(onPressed: _retry, child: Text(l.puzzlesRetry)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(onPressed: _next, child: Text(l.puzzlesSkip)),
                ),
              ],
            ),
          },
        ),
      ),
    );
  }
}

/// Сложность задачи звёздами. Иконками, а не символом «★»: в шрифте его нет.
class DifficultyStars extends StatelessWidget {
  const DifficultyStars(this.count, {super.key, this.size = 14});

  final int count;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [for (var i = 0; i < count; i++) Icon(Icons.star_rounded, size: size, color: t.accentText)],
    );
  }
}
