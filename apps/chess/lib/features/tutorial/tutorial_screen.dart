import 'dart:async';

import 'package:chess/app/nav/app_nav.dart';
import 'package:chess/app/nav/app_route.dart';
import 'package:chess/app/nav/duo_frame.dart';
import 'package:chess/app/theme.dart';
import 'package:chess/app/widgets.dart';
import 'package:chess/core/ads/ad_banner.dart';
import 'package:chess/core/analytics/analytics.dart';
import 'package:chess/core/feedback/feedback.dart';
import 'package:chess/core/settings/core_settings.dart';
import 'package:chess/core/storage/kv_store.dart';
import 'package:chess/features/board/board_layout.dart';
import 'package:chess/features/board/board_scene.dart';
import 'package:chess/features/board/board_theme.dart';
import 'package:chess/features/board/board_view.dart';
import 'package:chess/features/game/abandon.dart';
import 'package:chess/features/game/game_screen.dart';
import 'package:chess/features/game/match_controller.dart';
import 'package:chess/features/game/match_state.dart';
import 'package:chess/features/progress/progress_provider.dart';
import 'package:chess/features/settings/game_settings.dart';
import 'package:chess/features/tutorial/coach_finger.dart';
import 'package:chess/features/tutorial/lessons.dart';
import 'package:chess/l10n/l10n.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Пройденные уроки.
final lessonsDoneProvider = NotifierProvider<LessonsDone, Set<String>>(LessonsDone.new);

class LessonsDone extends Notifier<Set<String>> {
  static const _key = 'tutorial.done';

  @override
  Set<String> build() =>
      (ref.watch(kvStoreProvider).get<String>(_key) ?? '').split(',').where((s) => s.isNotEmpty).toSet();

  void mark(String id) {
    if (!state.contains(id)) {
      ref.read(analyticsProvider).send(AnalyticsEvent('lesson_done', {'id': id}));
    }
    state = {...state, id};
    ref.read(kvStoreProvider).put(_key, state.join(','));
    if (kLessons.every((l) => state.contains(l.id))) {
      ref.read(progressProvider.notifier).completeTutorial();
    }
  }
}

/// Список уроков и практика с «Новичком».
class TutorialScreen extends ConsumerWidget {
  const TutorialScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = BoardThemeScope.of(context);
    final done = ref.watch(lessonsDoneProvider);
    return Scaffold(
      // Баннер только на списках, где не играют.
      bottomNavigationBar: const AdBanner(placement: 'tutorial'),
      appBar: AppBar(title: Text(context.l10n.tutorialTitle), leading: shellLeading(context)),
      body: LayoutBuilder(
        builder: (context, box) {
          final wide = box.maxWidth >= 760;
          final cards = [
            for (final (i, l) in kLessons.indexed)
              Panel(
                onTap: () => navOf(context).push(LessonRoute(i)),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: done.contains(l.id) ? t.accentText : t.background,
                      child: done.contains(l.id)
                          ? Icon(Icons.check_rounded, color: t.onButton, size: 20)
                          : Text('${i + 1}', style: body(14, weight: 800, color: t.text)),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l.title.of(context), style: body(16, weight: 800, color: t.text)),
                          Text(l.subtitle.of(context), style: body(13, color: t.textMuted)),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: t.textMuted),
                  ],
                ),
              ),
          ];
          final practice = [
            FilledButton(
              onPressed: () async {
                const start = NewMatch(BotLevel.novice);
                if (!await confirmAbandon(context, ref, start) || !context.mounted) return;
                await navOf(context).push(const GameRoute(start));
              },
              style: wide ? FilledButton.styleFrom(minimumSize: const Size(280, 52)) : null,
              child: Text(context.l10n.tutorialPractice),
            ),
            const SizedBox(height: 8),
            Text(
              context.l10n.tutorialPracticeNote,
              textAlign: wide ? TextAlign.start : TextAlign.center,
              style: body(13, color: t.textMuted),
            ),
          ];
          if (!wide) {
            return ListView(
              padding: EdgeInsets.fromLTRB(16, 4, 16, DuoLayout.scrollEnd(context, 24)),
              children: [
                for (final c in cards) ...[c, const SizedBox(height: 10)],
                const SizedBox(height: 8),
                ...practice,
              ],
            );
          }
          // Планшет и десктоп: уроки сеткой, практика — отдельной строкой.
          return ListView(
            padding: EdgeInsets.fromLTRB(28, 8, 28, DuoLayout.scrollEnd(context, 24)),
            children: [
              GridView.count(
                crossAxisCount: box.maxWidth >= 1100 ? 3 : 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 3.6,
                children: cards,
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  practice.first,
                  const SizedBox(width: 16),
                  Expanded(child: practice.last),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Один урок: объяснения и задания по очереди.
class LessonScreen extends ConsumerStatefulWidget {
  const LessonScreen({super.key, required this.index});

  final int index;

  @override
  ConsumerState<LessonScreen> createState() => _LessonScreenState();
}

enum _TaskState { playing, success, retry }

class _LessonScreenState extends ConsumerState<LessonScreen> {
  int _step = 0;
  MatchController? _c;
  _TaskState _task = _TaskState.playing;
  bool _showHint = false;

  /// Подсказка пальцем: 0 — нет, 1 — стучит по фигуре, 2 — показывает ход.
  /// Включается, если игрок долго не трогает доску в задании.
  int _coach = 0;
  Timer? _idle;
  NormalMove? _solution;

  static const _idleFirst = Duration(seconds: 6);
  static const _idleDemo = Duration(seconds: 8);

  Lesson get lesson => kLessons[widget.index.clamp(0, kLessons.length - 1)];
  LessonStep get step => lesson.steps[_step];

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  @override
  void dispose() {
    _idle?.cancel();
    _c?.dispose();
    super.dispose();
  }

  /// Отсчёт бездействия заново: палец прячется, через [_idleFirst] стучит
  /// по фигуре, ещё через [_idleDemo] — показывает сам ход.
  void _armIdle() {
    _idle?.cancel();
    _coach = 0;
    if (step is! Task || _task != _TaskState.playing || _solution == null) return;
    _idle = Timer(_idleFirst, () {
      if (!mounted) return;
      setState(() => _coach = 1);
      _idle = Timer(_idleDemo, () {
        if (mounted) setState(() => _coach = 2);
      });
    });
  }

  void _onBoardTouch() {
    if (_coach == 0) {
      _armIdle();
      return;
    }
    setState(_armIdle);
  }

  void _prepare() {
    _c?.dispose();
    _c = null;
    _task = _TaskState.playing;
    _showHint = false;
    _solution = null;
    final s = step;
    if (s is Task) {
      // Ход-решение — для подсказки пальцем: первый, выполняющий цель.
      final g = s.game;
      for (final m in g.allMoves()) {
        if (s.accepts(g.play(m), m)) {
          _solution = m;
          break;
        }
      }
      final core = ref.read(coreSettingsProvider);
      final c = MatchController.fromPosition(
        fen: s.fen!,
        level: BotLevel.novice,
        timings: MatchTimings(reduceMotion: core.reduceMotion),
        onHumanPlay: (move) {
          final after = _c!.game;
          final ok = s.accepts(after, move);
          _idle?.cancel();
          setState(() {
            _task = ok ? _TaskState.success : _TaskState.retry;
            _coach = 0;
          });
          final fb = ref.read(gameFeedbackProvider);
          ok ? fb.unlock() : fb.undo();
        },
      );
      c.addListener(() {
        if (mounted) setState(() {});
      });
      _c = c;
      unawaited(c.start());
    }
    _armIdle();
  }

  void _next() {
    if (_step + 1 < lesson.steps.length) {
      setState(() {
        _step++;
        _prepare();
      });
      return;
    }
    ref.read(lessonsDoneProvider.notifier).mark(lesson.id);
    if (widget.index + 1 < kLessons.length) {
      navOf(context).replace(LessonRoute(widget.index + 1));
    } else {
      navOf(context).pop();
    }
  }

  void _retry() => setState(_prepare);

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    final ui = uiScaleOf(ref);
    final coordinates = ref.watch(gameSettingsProvider.select((s) => s.coordinates));
    final s = step;
    return Scaffold(
      appBar: AppBar(
        title: Text(lesson.title.of(context)),
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Text('${_step + 1} / ${lesson.steps.length}', style: body(14, weight: 700, color: t.textMuted)),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: BoardWithPanel(
          board: (_) => switch (s) {
            // Обучение — всегда классические фигуры, без армий персонажей.
            Explain() => BoardView(
              key: ValueKey('explain$_step'),
              scene: _explainScene(s),
              theme: t.classic,
              coordinates: coordinates,
              interactive: false,
            ),
            Task() => ValueListenableBuilder<MatchState>(
              valueListenable: _c!,
              builder: (context, st, _) => Listener(
                behavior: HitTestBehavior.translucent,
                onPointerDown: (_) => _onBoardTouch(),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: BoardView(
                        scene: st.scene,
                        theme: t.classic,
                        coordinates: coordinates,
                        interactive: st.phase == MatchPhase.humanMove && st.promotion == null,
                        onTapSquare: _c!.tapSquare,
                        onDrop: _c!.drop,
                        preview: _c!.previewFrom,
                        dragAssist: ref.watch(gameSettingsProvider.select((g) => g.dragAssist)),
                      ),
                    ),
                    if (_coach > 0 &&
                        _solution != null &&
                        _task == _TaskState.playing &&
                        st.phase == MatchPhase.humanMove &&
                        st.promotion == null)
                      Positioned.fill(
                        child: CoachFinger(
                          from: _solution!.from,
                          to: _solution!.to,
                          viewer: st.scene.viewer,
                          accent: t.accent,
                          demo: _coach == 2,
                          reduceMotion: ref.watch(coreSettingsProvider.select((c) => c.reduceMotion)),
                        ),
                      ),
                    if (st.promotion != null)
                      Positioned.fill(
                        child: PromotionPicker(side: st.human, onPick: _c!.choosePromotion, classic: true),
                      ),
                  ],
                ),
              ),
            ),
          },
          info: (_) => Panel(
            child: Text(_text(s), style: body(ui.text, weight: 500, color: t.text).copyWith(height: 1.4)),
          ),
          actions: _actions(s),
        ),
      ),
    );
  }

  String _text(LessonStep s) {
    if (s is Task) {
      if (_task == _TaskState.success) return s.success.of(context);
      if (_task == _TaskState.retry) return s.retry.of(context);
      final msg = _c?.value.notice?.text(context);
      final text = s.text.of(context);
      final hint = s.hint;
      final base = _showHint && hint != null ? '$text\n\n${context.l10n.tutorialHintLine(hint.of(context))}' : text;
      return msg == null ? base : '$base\n\n$msg';
    }
    return s.text.of(context);
  }

  Widget _actions(LessonStep s) {
    if (s is Explain || _task == _TaskState.success) {
      final last = _step + 1 == lesson.steps.length;
      return FilledButton(
        onPressed: _next,
        child: Text(
          last
              ? (widget.index + 1 < kLessons.length ? context.l10n.tutorialNextLesson : context.l10n.tutorialDone)
              : context.l10n.tutorialNext,
        ),
      );
    }
    if (_task == _TaskState.retry) {
      return FilledButton(onPressed: _retry, child: Text(context.l10n.tutorialRetry));
    }
    final hint = (s as Task).hint;
    return Row(
      children: [
        if (hint != null)
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _showHint ? null : () => setState(() => _showHint = true),
              icon: const Icon(Icons.lightbulb_outline_rounded),
              label: Text(context.l10n.tutorialHint),
            ),
          ),
      ],
    );
  }

  BoardScene _explainScene(Explain e) {
    final g = e.game;
    final from = e.movesFrom == null ? null : Square.fromName(e.movesFrom!);
    return BoardScene(
      position: g.position,
      human: Side.white,
      orientation: Side.white,
      selected: from,
      targets: {if (from != null) ...g.targetsFrom(from), for (final h in e.highlight) Square.fromName(h)},
      check: g.isCheck ? g.position.board.kingOf(g.turn) : null,
    );
  }
}
