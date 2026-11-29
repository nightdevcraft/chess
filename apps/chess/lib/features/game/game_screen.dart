import 'dart:async';
import 'dart:math';

import 'package:adaptive_nav/adaptive_nav.dart' show PaneToolbar, PaneToolbarItem;
import 'package:chess/app/backdrop.dart';
import 'package:chess/app/env.dart';
import 'package:chess/app/nav/app_nav.dart';
import 'package:chess/app/nav/app_route.dart';
import 'package:chess/app/nav/duo_frame.dart';
import 'package:chess/app/theme.dart';
import 'package:chess/app/widgets.dart';
import 'package:chess/core/ads/ad_service.dart';
import 'package:chess/core/ads/ads_coordinator.dart';
import 'package:chess/core/analytics/analytics.dart';
import 'package:chess/core/feedback/feedback.dart';
import 'package:chess/core/rate/rate_prompt_policy.dart';
import 'package:chess/core/remote_config/remote_config.dart';
import 'package:chess/core/settings/core_settings.dart';
import 'package:chess/features/board/board_painter.dart' show kBattleDuration;
import 'package:chess/features/board/board_scene.dart';
import 'package:chess/features/board/board_theme.dart';
import 'package:chess/features/board/board_view.dart';
import 'package:chess/features/board/piece_shapes.dart';
import 'package:chess/features/content/notation.dart';
import 'package:chess/features/content/tips.dart';
import 'package:chess/features/game/abandon.dart';
import 'package:chess/features/game/army_toggle.dart';
import 'package:chess/features/game/engine_service.dart';
import 'package:chess/features/game/game_layout.dart';
import 'package:chess/features/game/match_controller.dart';
import 'package:chess/features/game/match_state.dart';
import 'package:chess/features/game/match_store.dart';
import 'package:chess/features/game/rate_prompt.dart';
import 'package:chess/features/game/side_draw.dart';
import 'package:chess/features/menu/pack_offer.dart';
import 'package:chess/features/progress/progress.dart';
import 'package:chess/features/progress/progress_provider.dart';
import 'package:chess/features/progress/sticker_image.dart';
import 'package:chess/features/progress/styles_catalog.dart';
import 'package:chess/features/settings/game_settings.dart';
import 'package:chess/l10n/l10n.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Название уровня. Без [context] — по-русски; с ним — на языке интерфейса.
String levelName(BotLevel l, [BuildContext? context]) {
  final t = context?.l10n;
  return switch (l) {
    BotLevel.novice => t?.gameLevelNovice ?? 'Новичок',
    BotLevel.amateur => t?.gameLevelAmateur ?? 'Любитель',
    BotLevel.master => t?.gameLevelMaster ?? 'Мастер',
  };
}

/// Как начать партию.
sealed class MatchStart {
  const MatchStart();
}

final class NewMatch extends MatchStart {
  const NewMatch(this.level, {this.tournament = false, this.duo = false});

  final BotLevel level;
  final bool tournament;

  /// Вдвоём на одном устройстве.
  final bool duo;
}

final class ResumeMatch extends MatchStart {
  const ResumeMatch({this.tournament = false, this.duo = false});

  final bool tournament;
  final bool duo;
}

String sideName(BuildContext context, Side s) =>
    s == Side.white ? context.l10n.gameSideWhite : context.l10n.gameSideBlack;

/// «Ход белых», «Ход чёрных».
String sideTurn(BuildContext context, Side s) =>
    s == Side.white ? context.l10n.gameTurnWhite : context.l10n.gameTurnBlack;

/// Текст сообщения контроллера — на языке интерфейса.
extension MatchNoticeText on MatchNotice {
  String text(BuildContext context) {
    final t = context.l10n;
    return switch (this) {
      MatchNotice.check => t.gameNoticeCheck,
      MatchNotice.opponentCheck => t.gameNoticeOpponentCheck,
      MatchNotice.cannotMove => t.gameNoticeCannotMove,
      MatchNotice.mustAnswerCheck => t.gameNoticeMustAnswerCheck,
    };
  }
}

/// Заголовок итога партии.
String resultTitle(BuildContext context, GameResult r, {required bool won, required bool duo}) {
  final l = context.l10n;
  if (r.isDraw) {
    return switch (r.end) {
      GameEnd.stalemate => l.gameDrawStalemate,
      GameEnd.threefold => l.gameDrawRepetition,
      GameEnd.fiftyMoves => l.gameDrawFifty,
      GameEnd.insufficientMaterial => l.gameDrawMaterial,
      _ => l.gameDraw,
    };
  }
  if (duo) return l.gameSideWon(sideName(context, r.winner!));
  if (won) return r.end == GameEnd.checkmate ? l.gameWinMate : (r.end == GameEnd.resign ? l.gameWinResign : l.gameWin);
  return r.end == GameEnd.checkmate ? l.gameLossMate : l.gameLoss;
}

class GameScreen extends ConsumerStatefulWidget {
  const GameScreen({super.key, required this.start, this.debugController});

  final MatchStart start;

  /// Готовый контроллер — для тестов и скриншотов.
  final MatchController? debugController;

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen> with WidgetsBindingObserver {
  /// Сторож: ход компьютера не должен стоять бесконечно, даже если движок
  /// или таймер потерялись (так бывает после блокировки экрана).
  Timer? _watchdog;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        _startWatchdog();
        final c = _c;
        c?.appResumed();
        if (!_duo && c != null && c.value.result == null) {
          ref.read(adsCoordinatorProvider).onGameStarted();
        }
      case AppLifecycleState.paused || AppLifecycleState.hidden:
        _watchdog?.cancel();
        _watchdog = null;
      case _:
        break;
    }
  }

  void _startWatchdog() {
    _watchdog?.cancel();
    _watchdog = Timer.periodic(
      const Duration(seconds: 3),
      (_) => _c?.resumeIfStuck(after: const Duration(seconds: 12)),
    );
  }

  MatchController? _c;
  final _boardKey = GlobalKey(debugLabel: 'board');
  Square? _lastSelected;
  bool _overShown = false;
  bool _celebrate = false;
  bool get _tournament => switch (widget.start) {
    NewMatch(:final tournament) => tournament,
    ResumeMatch(:final tournament) => tournament,
  };

  bool get _duo => switch (widget.start) {
    NewMatch(:final duo) => duo,
    ResumeMatch(:final duo) => duo,
  };

  KvMatchStore get _store =>
      ref.read(_duo ? duoMatchStoreProvider : (_tournament ? tournamentMatchStoreProvider : matchStoreProvider));

  /// Переключатель «классические фигуры»; берём заранее — в [dispose]
  /// `ref` уже недоступен.
  late final ClassicPeek _peek;

  @override
  void initState() {
    super.initState();
    _peek = ref.read(classicPeekProvider.notifier);
    final settings = ref.read(gameSettingsProvider);
    final core = ref.read(coreSettingsProvider);
    final timings = MatchTimings(speed: settings.speed, reduceMotion: core.reduceMotion);
    MatchController? c = widget.debugController;
    if (c != null) {
      _c = c;
      c.addListener(_onState);
      return;
    }
    final engine = ref.read(engineServiceProvider);
    if (!_duo) engine.warmUp();
    if (widget.start is ResumeMatch) {
      final json = _store.load();
      if (json != null) {
        c = MatchController.resume(
          json,
          bot: engine.choose,
          hinter: engine.hint,
          store: _store,
          timings: timings,
          onFinished: _onFinished,
          autoConfirm: settings.autoConfirm,
        );
      }
    }
    if (c == null && _duo) {
      c = MatchController.duo(
        store: _store,
        timings: timings,
        onFinished: _onFinished,
        autoConfirm: settings.autoConfirm,
      );
      ref.read(analyticsProvider).send(AnalyticsEvent('game_start', {'level': 'duo', 'duo': 1}));
    }
    WidgetsBinding.instance.addObserver(this);
    _startWatchdog();
    if (c != null) {
      _begin(c);
      return;
    }
    final level = switch (widget.start) {
      NewMatch(:final level) => level,
      ResumeMatch(:final tournament) => tournament ? BotLevel.master : settings.level,
    };
    unawaited(engine.newGame());
    if (settings.side == null) {
      // Жребий: цвет выбирают «кулаки» — партия начнётся после выбора.
      _drawLevel = level;
      return;
    }
    _startNew(level, settings.side);
  }

  /// Уровень партии, которая ждёт жребия; `null` — жребия нет.
  BotLevel? _drawLevel;

  void _startNew(BotLevel level, Side? human) {
    final settings = ref.read(gameSettingsProvider);
    final core = ref.read(coreSettingsProvider);
    final engine = ref.read(engineServiceProvider);
    final c = MatchController.newGame(
      level: level,
      human: human,
      bot: engine.choose,
      hinter: engine.hint,
      store: _store,
      timings: MatchTimings(speed: settings.speed, reduceMotion: core.reduceMotion),
      onFinished: _onFinished,
      autoConfirm: settings.autoConfirm,
    );
    ref
        .read(analyticsProvider)
        .send(
          AnalyticsEvent('game_start', {
            'level': level.name,
            'side': c.human.name,
            'tournament': _tournament ? 1 : 0,
            'duo': 0,
            'draw': _drawLevel != null ? 1 : 0,
          }),
        );
    _drawLevel = null;
    _begin(c);
  }

  void _begin(MatchController c) {
    // Классика вместо персонажей — только в той партии, где её включили.
    _peek.reset();
    // В турнире ходы назад не берут.
    c.allowTakeBack = !_tournament;
    _c = c;
    c.addListener(_onState);
    if (!_duo && c.value.result == null) ref.read(adsCoordinatorProvider).onGameStarted();
    unawaited(c.start());
  }

  @override
  void dispose() {
    // Вышли из партии — снова персонажи. После кадра: менять провайдер,
    // пока дерево разбирается, нельзя.
    final peek = _peek;
    unawaited(Future<void>.microtask(peek.reset));
    _watchdog?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _c?.removeListener(_onState);
    _c?.dispose();
    super.dispose();
  }

  void _onState() {
    final s = _c!.value;
    final fb = ref.read(gameFeedbackProvider);
    if (s.selected != null && s.selected != _lastSelected) fb.pick();
    _lastSelected = s.selected;
    if (s.isOver && !_overShown) {
      _overShown = true;
      final draw = s.result?.isDraw ?? false;
      final won = !draw && (s.duo || s.result?.winner == s.human);
      if (won) {
        setState(() => _celebrate = true);
        unawaited(fb.win(army: ref.read(selectedArmyProvider)));
      } else if (!draw) {
        fb.lose();
      }
      Future<void>.delayed(const Duration(milliseconds: 1300), () {
        if (mounted) _showResult();
      });
    }
  }

  void _onFinished(MatchSummary s) {
    ref
        .read(analyticsProvider)
        .send(
          AnalyticsEvent('game_end', {
            'level': _duo ? 'duo' : s.level.name,
            'duo': _duo ? 1 : 0,
            'side': s.human.name,
            'result': s.isDraw ? 'draw' : (s.humanWon ? 'win' : 'loss'),
            'end': s.result.end.name,
            'plies': s.plies,
            'resigned': s.resigned ? 1 : 0,
            'hints': s.usedHints,
            'minutes': s.duration.inMinutes,
            if (s.aiThinkMs.isNotEmpty) ...aiThinkStats(s.aiThinkMs),
            if (s.aiTimeouts > 0) 'ai_timeouts': s.aiTimeouts,
            if (ref.read(engineServiceProvider).failed) 'engine_failed': 1,
          }),
        );
    final before = ref.read(ownedItemsProvider);
    // Вдвоём — без рейтинга, достижений и рекламы: это не партия игрока.
    if (_duo) {
      ref.read(progressProvider.notifier).markEvent(ProgressEvent.duo);
      _newSticker = _firstNewSticker(before);
      return;
    }
    ref.read(progressProvider.notifier).recordMatch(s, inTournament: _tournament);
    _newSticker = _firstNewSticker(before);
    if (s.humanWon) unawaited(ref.read(ratePromptPolicyProvider).onWin());
    ref.read(adsCoordinatorProvider).onGameFinished();
  }

  Future<void> _hint() async {
    final c = _c!;
    if (c.value.phase != MatchPhase.humanMove || c.value.hintBusy) return;
    if (ref.read(coreSettingsProvider).unlockAll) {
      await c.showHint();
      return;
    }
    final progress = ref.read(progressProvider);
    final ads = ref.read(adsCoordinatorProvider);
    ref.read(analyticsProvider).send(AnalyticsEvent('hint', {'left': progress.hints}));
    if (progress.hints > 0) {
      final shown = await c.showHint();
      if (shown && mounted) ref.read(progressProvider.notifier).useHint();
      return;
    }
    if (!ads.service.isAvailable) {
      await c.showHint();
      return;
    }
    final ok = await _askAd(context.l10n.gameHintsOutTitle, context.l10n.gameHintsOutText);
    if (!ok) return;
    c.setHintWaiting(true);
    final progressNotifier = ref.read(progressProvider.notifier);
    final RewardOutcome outcome;
    try {
      outcome = await ads.showRewarded('hint');
    } finally {
      c.setHintWaiting(false);
    }
    if (!mounted) {
      if (outcome == RewardOutcome.rewarded) progressNotifier.refundHint();
      return;
    }
    if (outcome == RewardOutcome.rewarded) {
      final shown = await c.showHint();
      if (!shown) progressNotifier.refundHint();
    } else if (outcome == RewardOutcome.failed && mounted) {
      showToast(context, context.l10n.gameVideoFailed, icon: Icons.wifi_off_rounded);
    }
  }

  /// Сколько бесплатных откатов осталось; `null` — без ограничения (вдвоём,
  /// без рекламы, «для своих»).
  int? _undoLeft(MatchController c) {
    if (_duo || ref.read(coreSettingsProvider).unlockAll) return null;
    if (!ref.read(adsCoordinatorProvider).service.isAvailable) return null;
    final free = freeTakeBacks(ref.read(remoteConfigProvider).app);
    return max(0, free - c.takeBacks);
  }

  /// «Отменить»: несыгранный ход возвращается всегда; уже переданный —
  /// бесплатно [kFreeTakeBacks] раз за партию, дальше за ролик.
  Future<void> _undo() async {
    final c = _c;
    if (c == null || !c.value.canUndo || c.value.undoBusy) return;
    final left = _undoLeft(c);
    if (!c.undoIsTakeBack || left == null || left > 0) {
      c.undo();
      return;
    }
    final ok = await _askAd(context.l10n.gameUndoOutTitle, context.l10n.gameUndoOutText);
    if (!ok || !mounted) return;
    // Как у подсказки: пока грузится ролик, кнопка крутит ожидание.
    c.setUndoWaiting(true);
    final RewardOutcome outcome;
    try {
      outcome = await ref.read(adsCoordinatorProvider).showRewarded('undo');
    } finally {
      c.setUndoWaiting(false);
    }
    if (!mounted) return;
    if (outcome == RewardOutcome.rewarded) {
      c.undo();
    } else if (outcome == RewardOutcome.failed) {
      showToast(context, context.l10n.gameVideoFailed, icon: Icons.wifi_off_rounded);
    }
  }

  Future<bool> _askAd(String title, String text) async {
    final r = await showDialog<bool>(
      useRootNavigator: false,
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(context.l10n.gameNo)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(context.l10n.gameWatch)),
        ],
      ),
    );
    return r ?? false;
  }

  /// Стикер, открытый этой партией, — его покажет итог.
  CollectionItem? _newSticker;

  CollectionItem? _firstNewSticker(Set<String> before) {
    final now = ref.read(ownedItemsProvider);
    for (final st in kStickers) {
      if (now.contains(st.id) && !before.contains(st.id)) return st;
    }
    return null;
  }

  /// Персонаж на итоге партии: новый стикер, если партия его открыла, иначе —
  /// уже открытый стикер под настроение.
  (CollectionItem, bool)? _resultSticker(GameResult r, bool won) {
    final fresh = _newSticker;
    if (fresh != null) return (fresh, true);
    final id = r.isDraw
        ? 'sticker.20_gg'
        : _duo
        ? null
        : won
        ? 'sticker.09_yay'
        : 'sticker.16_oh_well';
    final item = id == null ? null : collectionItem(id);
    if (item == null || !ref.read(ownedItemsProvider).contains(item.id)) return null;
    return (item, false);
  }

  Future<void> _showResult() async {
    final s = _c!.value;
    final r = s.result!;
    final won = r.winner == s.human;
    final progress = ref.read(progressProvider);
    final sticker = _resultSticker(r, won);
    final action = await showAdaptiveSheet<String>(
      context: context,
      dismissible: false,
      scrollControlled: true,
      builder: (context, _) => GameResultSheet(
        result: r,
        won: won,
        level: s.level,
        streak: progress.streak,
        tournament: _tournament ? progress.tournament : null,
        duo: _duo,
        sticker: sticker?.$1,
        stickerIsNew: sticker?.$2 ?? false,
        tipSeed: debugResultTipSeed,
      ),
    );
    if (!mounted) return;
    var askedForReview = false;
    if (_duo) {
      // Вдвоём — ни просьбы об оценке, ни рекламы между партиями.
    } else if (won && ref.read(ratePromptPolicyProvider).shouldAsk()) {
      askedForReview = true;
      await askRate(ref);
      if (!mounted) return;
    } else {
      // Межстраничная — только здесь: партия окончена, итог закрыт.
      await ref.read(adsCoordinatorProvider).onBetweenGames();
    }
    if (!mounted) return;
    if (action == 'again') {
      final tournamentOn = _tournament && !(ref.read(progressProvider).tournament?.finished ?? false);
      final next = NewMatch(
        tournamentOn ? s.level : ref.read(gameSettingsProvider).level,
        tournament: tournamentOn,
        duo: _duo,
      );
      if (!await confirmAbandon(context, ref, next) || !mounted) {
        if (mounted) await _popAfterResult(askedForReview);
        return;
      }
      await navOf(context).replace(GameRoute(next));
    } else {
      await _popAfterResult(askedForReview);
    }
  }

  Future<void> _popAfterResult(bool askedForReview) async {
    if (askedForReview && !isWideShell(context)) {
      final entries = AppNav.maybeOf(context)?.state.active.entries;
      if (entries != null && entries.length >= 2 && entries[entries.length - 2].route is HomeRoute) {
        ref.read(packOfferPolicyProvider).deferOnReviewReturn();
      }
    }
    await navOf(context).pop();
  }

  /// Меню партии. Вдвоём на планшете у каждого игрока своё меню: [side] —
  /// чьё открыто, сдаётся именно он.
  Future<void> _menu([Side? side]) async {
    final c = _c!;
    final choice = await showAdaptiveSheet<String>(
      context: context,
      // Низкое окно (внешний экран iPhone Duo в альбоме) — с прокруткой:
      // все пункты не помещаются. Где помещаются, лист прежний.
      builder: (context, _) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.format_list_numbered_rounded),
              title: Text(context.l10n.gameMoves),
              onTap: () => Navigator.pop(context, 'moves'),
            ),
            ListTile(
              leading: const Icon(Icons.speed_rounded),
              title: Text(context.l10n.gameTempo(_speedLabel(c.timings.speed))),
              onTap: () => Navigator.pop(context, 'speed'),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.bolt_rounded),
              title: Text(context.l10n.settingsAutoConfirm),
              value: ref.read(gameSettingsProvider).autoConfirm,
              onChanged: (_) => Navigator.pop(context, 'autoconfirm'),
            ),
            ListTile(
              leading: const Icon(Icons.zoom_in_rounded),
              title: Text(context.l10n.settingsDragAssist),
              trailing: Text(
                dragAssistName(context, ref.read(gameSettingsProvider).dragAssist),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              onTap: () => Navigator.pop(context, 'loupe'),
            ),
            ListTile(
              leading: const Icon(Icons.flag_outlined),
              title: Text(context.l10n.gameResign),
              onTap: () => Navigator.pop(context, 'resign'),
            ),
            if (kDevTools)
              ListTile(
                leading: const Icon(Icons.bug_report_outlined),
                title: const Text('DEV: завершить партию'),
                onTap: () => Navigator.pop(context, 'dev_finish'),
              ),
          ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    switch (choice) {
      case 'moves':
        ref.read(progressProvider.notifier).markEvent(ProgressEvent.rollHistory);
        await showAdaptiveSheet<void>(
          context: context,
          scrollControlled: true,
          builder: (context, dialog) => _MoveListSheet(state: c.value, dialog: dialog),
        );
      case 'speed':
        final next = switch (c.timings.speed) {
          1.0 => 1.5,
          1.5 => 2.0,
          _ => 1.0,
        };
        c.timings = MatchTimings(speed: next, reduceMotion: c.timings.reduceMotion);
        ref.read(gameSettingsProvider.notifier).update((g) => g.copyWith(speed: next));
        setState(() {});
      case 'autoconfirm':
        final on = !ref.read(gameSettingsProvider).autoConfirm;
        ref.read(gameSettingsProvider.notifier).update((g) => g.copyWith(autoConfirm: on));
        // Действует сразу, в этой же партии. Включили, а ход уже сделан и
        // ждёт «Готово» — передаём его.
        c.autoConfirm = on;
        if (on && c.value.canConfirm) unawaited(c.confirm());
        setState(() {});
      case 'loupe':
        // По кругу: лупа → над пальцем → обычно.
        ref.read(gameSettingsProvider.notifier).update((g) {
          final i = kDragAssists.indexOf(g.dragAssist);
          return g.copyWith(dragAssist: kDragAssists[(i + 1) % kDragAssists.length]);
        });
      case 'resign':
        final ok = await showDialog<bool>(
          useRootNavigator: false,
          context: context,
          builder: (context) => AlertDialog(
            title: Text(context.l10n.gameResignTitle),
            content: Text(
              _duo ? context.l10n.gameResignDuo(sideName(context, side ?? c.value.human)) : context.l10n.gameResignText,
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: Text(context.l10n.gameKeepPlaying)),
              FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(context.l10n.gameResign)),
            ],
          ),
        );
        if (ok == true) await c.resign(loser: _duo ? side : null);
      case 'dev_finish':
        await _devFinish(c);
    }
  }

  /// Дев-инструмент: выбрать итог и закончить партию без игры.
  Future<void> _devFinish(MatchController c) async {
    final me = c.value.human;
    final them = me.opposite;
    final options = <(String, GameResult)>[
      ('Победа матом', GameResult(GameEnd.checkmate, winner: me)),
      ('Победа: соперник сдался', GameResult(GameEnd.resign, winner: me)),
      ('Поражение матом', GameResult(GameEnd.checkmate, winner: them)),
      ('Пат', const GameResult(GameEnd.stalemate)),
      ('Повторение', const GameResult(GameEnd.threefold)),
    ];
    final picked = await showAdaptiveSheet<GameResult>(
      context: context,
      builder: (context, _) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (label, r) in options) ListTile(title: Text(label), onTap: () => Navigator.pop(context, r)),
          ],
        ),
      ),
    );
    if (picked != null && mounted) c.debugFinish(picked);
  }

  String _speedLabel(double s) => s == 1 ? '1×' : (s == 1.5 ? '1.5×' : '2×');

  /// Клавиатура — для macOS и планшетов с клавиатурой.
  Map<ShortcutActivator, VoidCallback> _shortcuts(MatchController c) => {
    const SingleActivator(LogicalKeyboardKey.enter): () {
      if (c.value.canConfirm) unawaited(c.confirm());
    },
    const SingleActivator(LogicalKeyboardKey.space): () {
      if (c.value.canConfirm) unawaited(c.confirm());
    },
    const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): _undo,
    const SingleActivator(LogicalKeyboardKey.keyZ, control: true): _undo,
    const SingleActivator(LogicalKeyboardKey.backspace): _undo,
    const SingleActivator(LogicalKeyboardKey.escape): () => c.choosePromotion(null),
    const SingleActivator(LogicalKeyboardKey.keyH): () {
      if (!_duo) unawaited(_hint());
    },
  };

  @override
  Widget build(BuildContext context) {
    final level = _drawLevel;
    if (_c == null && level != null) {
      return Scaffold(
        body: SafeArea(
          child: SideDraw(
            onBack: () => unawaited(navOf(context).pop()),
            onDone: (side) => setState(() => _startNew(level, side)),
          ),
        ),
      );
    }
    final c = _c!;
    final theme = BoardThemeScope.of(context);
    final ui = uiScaleOf(ref);
    final core = ref.watch(coreSettingsProvider);
    final settings = ref.watch(gameSettingsProvider);
    final reduce = core.reduceMotion || MediaQuery.of(context).disableAnimations;
    final hints = ref.watch(progressProvider.select((p) => p.hints));
    final undoLeft = _undoLeft(c);
    final adsOn = ref.read(adsCoordinatorProvider).service.isAvailable;
    final unlockAll = ref.watch(coreSettingsProvider.select((s) => s.unlockAll));
    final padding = MediaQuery.paddingOf(context);
    final features = MediaQuery.displayFeaturesOf(context);
    final l = context.l10n;
    final duo = DuoLayout.of(context);
    void back() => unawaited(navOf(context).pop());
    // На iPhone Duo «В меню» и меню партии встают в системную колонку, как
    // просит Apple, и из шапки уходят: иначе пакет поставил бы туда свой
    // «Назад» рядом с нашим. Вдвоём за столом меню — у каждого игрока своё.
    // На остальных устройствах шапка прежняя.
    return PaneToolbar(
      navigation: PaneToolbarItem(icon: Icons.arrow_back_rounded, label: l.gameToMenu, onPressed: back),
      groups: [
        [PaneToolbarItem(icon: Icons.more_vert_rounded, label: l.gameMatchMenu, onPressed: _menu)],
      ],
      builder: (context, toolbar) {
        final vertical = toolbar.isVertical;
        final VoidCallback? onBack = vertical ? null : back;
        final VoidCallback? onMenu = vertical ? null : _menu;
        final symmetric = duo.duo && vertical;
        return Scaffold(
      body: Backdrop(
        child: CallbackShortcuts(
          bindings: _shortcuts(c),
          child: Focus(
            autofocus: true,
            // iPhone Duo с системной колонкой (внешний экран, внутренний в
            // альбоме): отступы сверху и снизу поровну — по большему из них,
            // доска посередине. Внутренний экран в портрете — шапка в строке
            // статуса, как у остальных экранов; везде ещё — как было.
            child: SafeArea(
              top: !symmetric,
              bottom: !symmetric,
              child: Padding(
                padding: symmetric
                    ? EdgeInsets.symmetric(vertical: max(padding.top, padding.bottom))
                    : EdgeInsets.zero,
                child: ValueListenableBuilder<MatchState>(
                valueListenable: c,
                builder: (context, s, _) => LayoutBuilder(
                  builder: (context, box) {
                    final size = box.biggest;
                    final fold = tabletopFold(features, size, origin: Offset(padding.left, padding.top));
                    final layout = gameLayoutFor(size, button: ui.button, fold: fold, preferWide: duo.duo);
                    final wide = layout == GameLayout.wide;
                    // Вдвоём играют друг напротив друга — и за телефоном, и за
                    // планшетом: доска не вертится, белые снизу, чёрные сверху.
                    final scene = _sceneFor(s, lastMove: settings.showLastMove, orientation: s.duo ? Side.white : null);
                    final board = KeyedSubtree(
                      key: _boardKey,
                      child: _boardStack(
                        c,
                        s,
                        scene,
                        theme,
                        reduce,
                        coordinates: settings.coordinates,
                        flipPicker: s.duo && s.human == Side.black,
                      ),
                    );
                    final confirm = settings.autoConfirm ? null : c.confirm;
                    if (s.duo) {
                      return _DuoTable(
                        state: s,
                        board: board,
                        ui: ui,
                        onBack: onBack,
                        onMenu: _menu,
                        onUndo: _undo,
                        onConfirm: confirm,
                      );
                    }
                    if (wide) {
                      return Row(
                        children: [
                          Expanded(
                            child: Padding(padding: kWideBoardPadding, child: board),
                          ),
                          SizedBox(
                            width: kSidePanelWidth,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(8, 16, 20, 16),
                              child: _SidePanel(
                                state: s,
                                ui: ui,
                                hints: hints,
                                undoLeft: undoLeft,
                                adsOn: adsOn,
                                unlockAll: unlockAll,
                                onBack: onBack,
                                onMenu: onMenu,
                                onUndo: _undo,
                                onConfirm: confirm,
                                onHint: s.duo ? null : _hint,
                              ),
                            ),
                          ),
                        ],
                      );
                    }
                    if (layout == GameLayout.wideLow) {
                      return Padding(
                        padding: kLowPadding,
                        child: Column(
                          children: [
                            Expanded(child: board),
                            const SizedBox(height: kLowGap),
                            _LowBar(
                              state: s,
                              ui: ui,
                              hints: hints,
                              undoLeft: undoLeft,
                              adsOn: adsOn,
                              unlockAll: unlockAll,
                              onBack: onBack,
                              onMenu: onMenu,
                              onUndo: _undo,
                              onConfirm: confirm,
                              onHint: s.duo ? null : _hint,
                            ),
                          ],
                        ),
                      );
                    }
                    final compact = layout == GameLayout.compact;
                    final topBar = _TopBar(state: s, onBack: onBack, onMenu: onMenu, compact: compact);
                    final tabletop = layout == GameLayout.tabletop;
                    final controls = Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: columnSide(layout, size.width) == 24 || (tabletop && size.width >= 600)
                              ? 520
                              : (compact || tabletop ? 360 : double.infinity),
                        ),
                        child: _Controls(
                          state: s,
                          ui: ui,
                          hints: hints,
                          undoLeft: undoLeft,
                          adsOn: adsOn,
                          unlockAll: unlockAll,
                          onUndo: _undo,
                          onConfirm: confirm,
                          onHint: s.duo ? null : _hint,
                          compact: compact || tabletop,
                        ),
                      ),
                    );
                    final top = s.human.opposite;
                    final group = Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: columnSide(layout, size.width)),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _PlayerStrip(state: s, side: top, compact: compact),
                            Flexible(child: AspectRatio(aspectRatio: 1, child: board)),
                            _PlayerStrip(state: s, side: s.human, compact: compact),
                          ],
                        ),
                      ),
                    );
                    if (tabletop) {
                      final f = fold!;
                      return Column(
                        children: [
                          SizedBox(
                            height: f.top - kFoldClearance,
                            child: Padding(padding: const EdgeInsets.fromLTRB(8, 8, 8, 0), child: board),
                          ),
                          SizedBox(height: f.bottom - f.top + 2 * kFoldClearance),
                          Expanded(
                            child: Column(
                              children: [
                                topBar,
                                Expanded(
                                  child: Center(child: _MessageLine(state: s)),
                                ),
                                controls,
                              ],
                            ),
                          ),
                        ],
                      );
                    }
                    return Column(
                      children: [
                        topBar,
                        Expanded(child: group),
                        _MessageLine(state: s, compact: compact),
                        controls,
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
      ),
        );
      },
    );
  }

  Widget _boardStack(
    MatchController c,
    MatchState s,
    BoardScene scene,
    BoardTheme theme,
    bool reduce, {
    required bool coordinates,
    bool flipPicker = false,
  }) {
    final battle = ref.read(gameSettingsProvider).battleFx;
    c.battleHold = (f) =>
        battleFollows(f, battle: battle, reduceMotion: reduce, theme: theme) ? kBattleDuration : Duration.zero;
    return Stack(
      children: [
        Positioned.fill(
          child: BoardView(
            scene: scene,
            theme: theme,
            coordinates: coordinates,
            reduceMotion: reduce,
            celebrate: _celebrate,
            winner: s.result?.winner,
            battle: ref.watch(gameSettingsProvider.select((g) => g.battleFx)),
            dragAssist: ref.watch(gameSettingsProvider.select((g) => g.dragAssist)),
            onBattleHit: () => ref.read(gameFeedbackProvider).battle(ref.read(selectedArmyProvider)),
            interactive: s.phase == MatchPhase.humanMove && s.promotion == null,
            onTapSquare: c.tapSquare,
            onDrop: c.drop,
            preview: c.previewFrom,
            onFlightLanded: (f) {
              final fb = ref.read(gameFeedbackProvider);
              if (f.reverse) {
                fb.undo();
              } else if (f.captured != null) {
                fb.bearOff();
              } else {
                fb.place();
              }
            },
          ),
        ),
        if (s.promotion != null)
          Positioned.fill(
            // Вдвоём за столом чёрные сидят напротив — окно повёрнуто к ним.
            child: RotatedBox(
              quarterTurns: flipPicker ? 2 : 0,
              child: PromotionPicker(side: s.human, onPick: c.choosePromotion),
            ),
          ),
      ],
    );
  }

  BoardScene _sceneFor(MatchState st, {required bool lastMove, Side? orientation}) {
    final s = st.scene;
    if (lastMove && orientation == null) return s;
    return BoardScene(
      position: s.position,
      human: s.human,
      orientation: orientation,
      movable: s.movable,
      selected: s.selected,
      targets: s.targets,
      flight: s.flight,
      hint: s.hint,
      lastMove: lastMove ? s.lastMove : null,
      check: s.check,
      promotion: s.promotion,
    );
  }
}

/// Контроллер партии экрана [state] (`State` от [GameScreen]) — для тестов
/// на сохранение партии при смене раскладки.
@visibleForTesting
MatchController? matchOf(State<GameScreen> state) => (state as _GameScreenState)._c;

/// Совет на итоге партии — случайный; эталоны подставляют постоянное зерно.
@visibleForTesting
int? debugResultTipSeed;

/// Выбор фигуры для превращения пешки — поверх доски.
class PromotionPicker extends StatelessWidget {
  const PromotionPicker({super.key, required this.side, required this.onPick, this.classic = false});

  final Side side;
  final void Function(Role? role) onPick;

  /// Классические фигуры, как на доске задач и обучения.
  final bool classic;

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    const roles = [Role.queen, Role.rook, Role.bishop, Role.knight];
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onPick(null),
      child: ColoredBox(
        color: t.background.withValues(alpha: 0.55),
        // На узкой доске четыре плитки по 64 не помещаются — окно ужимается.
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Material(
                color: t.surface,
                borderRadius: BorderRadius.circular(22),
                elevation: 6,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(context.l10n.gamePromoteTitle, style: body(15, weight: 700, color: t.text)),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final r in roles)
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () => onPick(r),
                                child: Container(
                                  width: 64,
                                  height: 64,
                                  decoration: BoxDecoration(
                                    color: t.squareLight,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  padding: const EdgeInsets.all(6),
                                  child: PieceIcon(role: r, side: side, theme: classic ? t.classic : t, size: 52),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Перевес в материале у стороны [side] (пешки); 0 — поровну.
int _materialFor(MatchState s, Side side) => s.game.materialBalance * (side == Side.white ? 1 : -1);

/// Взятые у соперника фигуры и перевес: «♟♟♞ +3».
class _Captured extends StatelessWidget {
  const _Captured({required this.state, required this.side, this.size = 18});

  final MatchState state;
  final Side side;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    final taken = state.game.lostBy(side.opposite);
    final plus = _materialFor(state, side);
    if (taken.isEmpty && plus <= 0) return const SizedBox.shrink();
    // Взятых может быть много, а места мало (полоса игроков на внешнем экране
    // iPhone Duo в альбоме — 80 pt): тогда строка целиком ужимается, а не
    // вылезает за край. Где помещается — прежний размер.
    // Мелкие фигуры цвета фона (чёрные на тёмной панели, белые на светлой)
    // не видны — под них подложка цвета клетки другого тона, как на доске.
    final dark = ThemeData.estimateBrightnessForColor(t.surface) == Brightness.dark;
    final pieceDark = side.opposite == Side.black;
    final Widget pieces = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Фигуры внахлёст, как на доске у игрока сбоку.
        for (final r in taken)
          SizedBox(
            width: size * 0.7,
            height: size,
            child: OverflowBox(
              maxWidth: size,
              // Мелко — классическими фигурами: персонажа армии в 14 pt не разглядеть.
              child: PieceIcon(role: r, side: side.opposite, theme: t.classic, size: size),
            ),
          ),
      ],
    );
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (taken.isNotEmpty)
            dark == pieceDark
                ? DecoratedBox(
                    decoration: BoxDecoration(
                      color: pieceDark ? t.squareLight : t.squareDark,
                      borderRadius: BorderRadius.circular(size * 0.35),
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: size * 0.25, vertical: 1),
                      child: pieces,
                    ),
                  )
                : pieces,
          if (plus > 0) ...[const SizedBox(width: 6), Text('+$plus', style: body(13, weight: 700, color: t.textMuted))],
        ],
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.state, required this.onBack, required this.onMenu, this.compact = false});

  final MatchState state;

  /// `null` — кнопка в системной колонке iPhone Duo, в шапке её нет.
  final VoidCallback? onBack;
  final VoidCallback? onMenu;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    final l = context.l10n;
    final tight = compact ? const BoxConstraints.tightFor(width: 44, height: 44) : null;
    // Строка поднята в строку статуса (внутренний экран iPhone Duo в
    // портрете): меню партии — не под часами. Везде ещё резерв нулевой.
    final reserve = DuoLayout.statusReserveOf(context);
    return Padding(
      padding: compact
          ? EdgeInsets.fromLTRB(4, 2, 4 + reserve, 2)
          : EdgeInsets.fromLTRB(4, 4, 4 + reserve, 2),
      child: Row(
        children: [
          if (onBack != null)
            IconButton(
              onPressed: onBack,
              icon: const Icon(Icons.arrow_back_rounded),
              tooltip: l.gameToMenu,
              constraints: tight,
              padding: compact ? EdgeInsets.zero : null,
              style: compact ? const ButtonStyle(tapTargetSize: MaterialTapTargetSize.shrinkWrap) : null,
            ),
          Expanded(
            child: Text(
              l.gameVariantMove(state.duo ? l.menuDuo : l.gameVariantChess, state.moveNumber),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: body(14, weight: 700, color: t.textMuted),
            ),
          ),
          ArmyToggle(size: compact ? 44 : 48, filled: false),
          if (onMenu != null)
            IconButton(
              onPressed: onMenu,
              icon: const Icon(Icons.more_vert_rounded),
              tooltip: l.gameMatchMenu,
              constraints: tight,
              padding: compact ? EdgeInsets.zero : null,
              style: compact ? const ButtonStyle(tapTargetSize: MaterialTapTargetSize.shrinkWrap) : null,
            ),
        ],
      ),
    );
  }
}

/// Строка игрока у края доски: цвет, имя, «думает…» и взятые фигуры.
class _PlayerStrip extends StatelessWidget {
  const _PlayerStrip({required this.state, required this.side, this.compact = false});

  final MatchState state;
  final Side side;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    final me = side == state.human;
    final name = state.duo ? sideName(context, side) : (me ? context.l10n.gameYou : levelName(state.level, context));
    final thinking = !me && !state.duo && (state.phase == MatchPhase.aiThinking || state.phase == MatchPhase.aiMoving);
    final active = state.duo ? state.game.turn == side && !state.isOver : (me ? state.isHumanTurn : thinking);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 6, vertical: compact ? 4 : 8),
      child: Row(
        children: [
          _SideDot(side: side, size: compact ? 14 : 16),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: body(compact ? 14 : 15, weight: active ? 800 : 600, color: active ? t.text : t.textMuted),
            ),
          ),
          if (thinking) ...[
            const SizedBox(width: 8),
            SizedBox.square(dimension: 12, child: CircularProgressIndicator(strokeWidth: 1.8, color: t.accent)),
          ],
          const Spacer(),
          _Captured(state: state, side: side, size: compact ? 16 : 18),
        ],
      ),
    );
  }
}

class _SideDot extends StatelessWidget {
  const _SideDot({required this.side, this.size = 16});

  final Side side;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    final s = side == Side.white ? t.lightChecker : t.darkChecker;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: s.colors),
        border: Border.all(color: s.rim, width: 1.5),
      ),
    );
  }
}

class _MessageLine extends StatelessWidget {
  const _MessageLine({required this.state, this.compact = false});

  final MatchState state;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    final l = context.l10n;
    String? text = state.notice?.text(context);
    text ??= switch (state.phase) {
      MatchPhase.humanMove =>
        state.canConfirm
            ? l.gameMovePlayed
            : state.duo
            ? sideTurn(context, state.human)
            : (state.game.ply < 2 && state.selected == null
                  ? (state.human == Side.white ? l.gameYouPlayWhite : l.gameYouPlayBlack)
                  : (state.selected == null ? l.gamePickPiece : l.gamePickSquare)),
      MatchPhase.aiThinking || MatchPhase.aiMoving => state.game.ply == 0 ? l.gameYouPlayBlack : l.gameOpponentMoving,
      _ => null,
    };
    final warn = state.notice == MatchNotice.check || state.notice == MatchNotice.mustAnswerCheck;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 30),
      child: Center(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: Text(
            text ?? '',
            key: ValueKey(text),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: body(
              compact ? 12.5 : 14,
              weight: warn ? 800 : 600,
              color: state.notice != null ? t.accentText : t.textMuted,
            ).copyWith(height: compact ? 1.15 : null),
          ),
        ),
      ),
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({
    required this.state,
    required this.ui,
    required this.hints,
    this.undoLeft,
    this.adsOn = false,
    required this.unlockAll,
    required this.onUndo,
    required this.onConfirm,
    required this.onHint,
    this.compact = false,
  });

  final MatchState state;
  final UiScale ui;
  final int hints;

  /// Бесплатных откатов осталось; `null` — без ограничения.
  final int? undoLeft;

  /// Есть реклама: кончились бесплатные — значок ▶ (за ролик).
  final bool adsOn;
  final bool unlockAll;
  final VoidCallback onUndo;

  /// `null` — ход передаётся сам, кнопки «Готово» нет.
  final VoidCallback? onConfirm;

  /// `null` — подсказок нет (игра вдвоём), кнопка скрыта.
  final VoidCallback? onHint;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final extra = compact ? 0.0 : 6.0;
    Widget child;
    switch (state.phase) {
      case MatchPhase.humanMove || MatchPhase.aiThinking || MatchPhase.aiMoving:
        child = Row(
          key: const ValueKey('move'),
          children: [
            _RoundButton(
              icon: Icons.undo_rounded,
              label: undoLabel(context, undoLeft),
              onTap: state.canUndo && !state.undoBusy ? onUndo : null,
              size: ui.button,
              busy: state.undoBusy,
              count: undoLeft == null || undoLeft == 0 ? null : undoLeft,
              ad: undoLeft == 0,
            ),
            if (onHint != null) ...[
              const SizedBox(width: 10),
              _RoundButton(
                icon: Icons.lightbulb_outline_rounded,
                label: hints > 0 && !unlockAll ? context.l10n.gameHintDotCount(hints) : context.l10n.gameHint,
                onTap: state.phase == MatchPhase.humanMove && !state.hintBusy ? onHint : null,
                size: ui.button,
                busy: state.hintBusy,
                count: hints > 0 && !unlockAll ? hints : null,
                ad: hints == 0 && !unlockAll && adsOn,
              ),
            ],
            const SizedBox(width: 10),
            Expanded(
              child: onConfirm == null
                  ? const SizedBox.shrink()
                  : FilledButton(
                      onPressed: state.canConfirm ? onConfirm : null,
                      style: FilledButton.styleFrom(minimumSize: Size.fromHeight(ui.button)),
                      child: Text(context.l10n.gameDone),
                    ),
            ),
          ],
        );
      default:
        child = SizedBox(height: ui.button);
    }
    return Padding(
      padding: compact ? const EdgeInsets.fromLTRB(16, 2, 16, 8) : const EdgeInsets.fromLTRB(16, 4, 16, 14),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: ui.button + extra),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.size,
    this.busy = false,
    this.count,
    this.ad = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final double size;
  final bool busy;

  /// Сколько осталось (подсказок, бесплатных отмен) — кружком в углу.
  final int? count;

  /// Бесплатные кончились, дальше — за ролик: в углу значок ▶.
  final bool ad;

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    final Widget button = Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: Material(
          color: t.surface,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox.square(
              dimension: size,
              child: busy
                  ? Center(
                      child: SizedBox.square(
                        dimension: size * 0.4,
                        child: CircularProgressIndicator(strokeWidth: 2.4, color: t.accent),
                      ),
                    )
                  : Icon(icon, color: onTap == null ? t.textMuted.withValues(alpha: 0.4) : t.text),
            ),
          ),
        ),
      ),
    );
    final c = count;
    if (busy || (c == null && !ad)) return button;
    final faded = onTap == null;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        button,
        Positioned(
          right: -2,
          top: -2,
          child: IgnorePointer(
            child: Opacity(
              opacity: faded ? 0.45 : 1,
              child: Container(
                constraints: BoxConstraints(minWidth: size * 0.36, minHeight: size * 0.36),
                padding: const EdgeInsets.symmetric(horizontal: 5),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: t.accent,
                  borderRadius: BorderRadius.circular(size),
                  border: Border.all(color: t.background, width: 2),
                ),
                child: ad
                    ? Icon(Icons.play_arrow_rounded, size: size * 0.24, color: t.background)
                    : Text(
                        '$c',
                        style: TextStyle(
                          fontSize: size * 0.2,
                          fontWeight: FontWeight.w800,
                          color: t.background,
                          height: 1,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class GameResultSheet extends StatelessWidget {
  const GameResultSheet({
    super.key,
    required this.result,
    required this.won,
    required this.level,
    required this.streak,
    this.tournament,
    this.duo = false,
    this.sticker,
    this.stickerIsNew = false,
    this.tipSeed,
  });

  /// Зерно выбора совета — для воспроизводимых голденов.
  final int? tipSeed;

  /// Персонаж над заголовком; [stickerIsNew] — его открыла эта партия.
  final CollectionItem? sticker;
  final bool stickerIsNew;

  final GameResult result;
  final bool won;
  final BotLevel level;
  final int streak;
  final Tournament? tournament;
  final bool duo;

  @override
  Widget build(BuildContext context) {
    void choose(String action) {
      if (ModalRoute.of(context)?.isCurrent == true) Navigator.pop(context, action);
    }

    final t = BoardThemeScope.of(context);
    final l = context.l10n;
    final title = resultTitle(context, result, won: won, duo: duo);
    final tips = tipsFor();
    final tip = tips[Random(tipSeed).nextInt(tips.length)].of(context);
    return SafeArea(
      child: SingleChildScrollView(
        // Сверху отступ: стикер не должен упираться в край окна.
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (sticker != null) ...[
              Center(child: SizedBox.square(dimension: 104, child: StickerImage(sticker!))),
              if (stickerIsNew)
                Text(
                  l.gameNewSticker(sticker!.name?.of(context) ?? ''),
                  textAlign: TextAlign.center,
                  style: body(13, weight: 800, color: t.accentText),
                ),
              const SizedBox(height: 6),
            ],
            Text(
              title,
              textAlign: TextAlign.center,
              style: headline(t, 26, color: won || duo ? t.accentText : t.text),
            ),
            const SizedBox(height: 8),
            if (!duo)
              Text(
                result.isDraw ? '${l.gameDraw} · ${levelName(level, context)}' : levelName(level, context),
                textAlign: TextAlign.center,
                style: body(15, weight: 600, color: t.textMuted),
              ),
            if (!duo && won && streak >= 2) ...[
              const SizedBox(height: 6),
              Text(
                l.gameWinStreak(streak),
                textAlign: TextAlign.center,
                style: body(15, weight: 700, color: t.accentText),
              ),
            ],
            if (tournament != null) ...[
              const SizedBox(height: 10),
              Text(
                l.gameTournamentProgress(tournament!.wins, tournament!.played, Tournament.winsNeeded),
                textAlign: TextAlign.center,
                style: body(14, weight: 600, color: t.text),
              ),
            ],
            const SizedBox(height: 16),
            Panel(
              child: Text(tip, style: body(14, color: t.textMuted)),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => choose('again'),
              child: Text(tournament != null && !tournament!.finished ? l.gameNextGame : l.gameAnotherGame),
            ),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: () => choose('menu'), child: Text(l.gameToMenu)),
          ],
        ),
      ),
    );
  }
}

/// Ходы партии парами: «1. e4 e5».
class _MoveList extends StatelessWidget {
  const _MoveList({required this.state});

  final MatchState state;

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    final g = state.game;
    final lang = context.lang;
    final sans = [for (final s in g.sans) localSan(s, lang)];
    if (sans.isEmpty) {
      return Text(context.l10n.gameNoMovesYet, style: body(13.5, color: t.textMuted));
    }
    // Партия с позиции могла начаться ходом чёрных.
    final blackFirst = g.positions.first.turn == Side.black;
    final firstNo = g.positions.first.fullmoves;
    final rows = <(int, String?, String?)>[];
    var i = 0;
    var no = firstNo;
    if (blackFirst) {
      rows.add((no, null, sans[0]));
      i = 1;
      no++;
    }
    for (; i < sans.length; i += 2) {
      rows.add((no, sans[i], i + 1 < sans.length ? sans[i + 1] : null));
      no++;
    }
    final style = body(14, weight: 600, color: t.text);
    final muted = body(13.5, weight: 600, color: t.textMuted);
    final list = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (n, w, b) in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                SizedBox(width: 36, child: Text('$n.', style: muted)),
                Expanded(child: Text(w ?? '…', style: style)),
                Expanded(child: Text(b ?? '', style: style)),
              ],
            ),
          ),
      ],
    );
    return SingleChildScrollView(reverse: true, child: list);
  }
}

class _MoveListSheet extends StatelessWidget {
  const _MoveListSheet({required this.state, this.dialog = false});

  final MatchState state;
  final bool dialog;

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(context.l10n.gameMoves, style: display(20, color: t.text)),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * (dialog ? 0.5 : 0.6)),
              child: _MoveList(state: state),
            ),
          ],
        ),
      ),
    );
  }
}

/// Кнопки хода одной строкой: отмена, подсказка, «Готово».
List<Widget> _moveActions(
  BuildContext context,
  MatchState s,
  UiScale ui, {
  required int hints,
  int? undoLeft,
  bool adsOn = false,
  required bool unlockAll,
  required VoidCallback onUndo,
  required VoidCallback? onConfirm,
  required VoidCallback? onHint,
}) {
  final aiTurn = s.phase == MatchPhase.aiThinking || s.phase == MatchPhase.aiMoving;
  if (s.phase != MatchPhase.humanMove && !aiTurn) return const [];
  final l = context.l10n;
  return [
    _RoundButton(
      icon: Icons.undo_rounded,
      label: undoLabel(context, undoLeft),
      onTap: s.canUndo && !s.undoBusy ? onUndo : null,
      size: ui.button,
      busy: s.undoBusy,
      count: undoLeft == null || undoLeft == 0 ? null : undoLeft,
      ad: undoLeft == 0,
    ),
    if (onHint != null) ...[
      const SizedBox(width: 10),
      _RoundButton(
        icon: Icons.lightbulb_outline_rounded,
        label: hints > 0 && !unlockAll ? l.gameHintDotCount(hints) : l.gameHint,
        onTap: s.phase == MatchPhase.humanMove && !s.hintBusy ? onHint : null,
        size: ui.button,
        busy: s.hintBusy,
        count: hints > 0 && !unlockAll ? hints : null,
        ad: hints == 0 && !unlockAll && adsOn,
      ),
    ],
    if (onConfirm != null) ...[
      const SizedBox(width: 10),
      FilledButton(
        onPressed: s.canConfirm ? onConfirm : null,
        style: FilledButton.styleFrom(minimumSize: Size(160, ui.button)),
        child: Text(l.gameDone),
      ),
    ],
  ];
}

/// Строка под доской на широком низком экране.
class _LowBar extends StatelessWidget {
  const _LowBar({
    required this.state,
    required this.ui,
    required this.hints,
    this.undoLeft,
    this.adsOn = false,
    required this.unlockAll,
    required this.onBack,
    required this.onMenu,
    required this.onUndo,
    required this.onConfirm,
    required this.onHint,
  });

  final MatchState state;
  final UiScale ui;
  final int hints;

  /// Бесплатных откатов осталось; `null` — без ограничения.
  final int? undoLeft;

  /// Есть реклама: кончились бесплатные — значок ▶ (за ролик).
  final bool adsOn;
  final bool unlockAll;
  final VoidCallback? onBack;
  final VoidCallback? onMenu;
  final VoidCallback onUndo;
  final VoidCallback? onConfirm;
  final VoidCallback? onHint;

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    final s = state;
    final l = context.l10n;
    final opp = s.human.opposite;
    final aiTurn = s.phase == MatchPhase.aiThinking || s.phase == MatchPhase.aiMoving;
    Widget player(Side side, String name, bool active) => Row(
      children: [
        _SideDot(side: side),
        const SizedBox(width: 8),
        // Имя — сколько ему нужно (длинное — с многоточием), остальное —
        // взятым фигурам: при двух `Flexible` им доставалась только половина.
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 110),
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: body(14, weight: active ? 800 : 600, color: active ? t.text : t.textMuted),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: _Captured(state: s, side: side, size: 14),
          ),
        ),
      ],
    );
    return Container(
      height: lowBarHeight(ui.button),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(color: t.surface, borderRadius: BorderRadius.circular(18)),
      child: Row(
        children: [
          if (onBack case final back?) ...[
            _SquareButton(icon: Icons.arrow_back_rounded, tooltip: l.gameToMenu, onTap: back),
            const SizedBox(width: 8),
          ],
          if (onMenu case final menu?) ...[
            _SquareButton(icon: Icons.more_vert_rounded, tooltip: l.gameMatchMenu, onTap: menu),
            const SizedBox(width: 8),
          ],
          const ArmyToggle(),
          const SizedBox(width: 6),
          // Игрокам — больше места, чем подсказке: взятых фигур к концу
          // партии полтора десятка, и в прежние 190 pt они не помещались.
          Expanded(
            flex: 3,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                player(opp, s.duo ? sideName(context, opp) : levelName(s.level, context), aiTurn),
                const SizedBox(height: 4),
                player(s.human, s.duo ? sideName(context, s.human) : l.gameYou, !aiTurn && !s.isOver),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(flex: 2, child: _MessageLine(state: s)),
          const SizedBox(width: 10),
          ..._moveActions(
            context,
            s,
            ui,
            hints: hints,
            undoLeft: undoLeft,
            adsOn: adsOn,
            unlockAll: unlockAll,
            onUndo: onUndo,
            onConfirm: onConfirm,
            onHint: onHint,
          ),
        ],
      ),
    );
  }
}

/// Боковая панель партии на широком экране: игроки, ходы, кнопки.
class _SidePanel extends StatelessWidget {
  const _SidePanel({
    required this.state,
    required this.ui,
    required this.hints,
    this.undoLeft,
    this.adsOn = false,
    required this.unlockAll,
    required this.onBack,
    required this.onMenu,
    required this.onUndo,
    required this.onConfirm,
    required this.onHint,
  });

  final MatchState state;
  final UiScale ui;
  final int hints;

  /// Бесплатных откатов осталось; `null` — без ограничения.
  final int? undoLeft;

  /// Есть реклама: кончились бесплатные — значок ▶ (за ролик).
  final bool adsOn;
  final bool unlockAll;
  final VoidCallback? onBack;
  final VoidCallback? onMenu;
  final VoidCallback onUndo;
  final VoidCallback? onConfirm;
  final VoidCallback? onHint;

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    final s = state;
    final opp = s.human.opposite;
    final aiTurn = s.phase == MatchPhase.aiThinking || s.phase == MatchPhase.aiMoving;
    final humanTurn = !aiTurn && !s.isOver;
    final l = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (onBack case final back?) ...[
              _SquareButton(icon: Icons.arrow_back_rounded, tooltip: l.gameToMenu, onTap: back),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Text(
                l.gameVariantMove(l.gameVariantChess, s.moveNumber),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: body(14, weight: 700, color: t.textMuted),
              ),
            ),
            const ArmyToggle(),
            if (onMenu case final menu?) ...[
              const SizedBox(width: 8),
              _SquareButton(icon: Icons.more_vert_rounded, tooltip: l.gameMatchMenu, onTap: menu),
            ],
          ],
        ),
        const SizedBox(height: 14),
        _PlayerCard(
          state: s,
          side: opp,
          name: s.duo ? sideName(context, opp) : levelName(s.level, context),
          active: s.duo ? false : aiTurn,
          status: aiTurn && !s.duo ? l.gameStatusMoving : null,
        ),
        const SizedBox(height: 10),
        _PlayerCard(
          state: s,
          side: s.human,
          name: s.duo ? sideName(context, s.human) : l.gameYou,
          active: humanTurn,
          status: humanTurn ? l.gameStatusYourTurn : null,
        ),
        const SizedBox(height: 12),
        _MessageLine(state: s),
        const SizedBox(height: 10),
        Text(
          l.gameMoves.toUpperCase(),
          style: body(11.5, weight: 800, color: t.textMuted).copyWith(letterSpacing: 0.6),
        ),
        const SizedBox(height: 6),
        Expanded(child: _MoveList(state: s)),
        const SizedBox(height: 14),
        ..._actions(context, t),
      ],
    );
  }

  static final _compact = OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8));

  List<Widget> _actions(BuildContext context, BoardTheme t) {
    final s = state;
    final bigStyle = FilledButton.styleFrom(minimumSize: Size.fromHeight(ui.button + 8));
    switch (s.phase) {
      case MatchPhase.humanMove || MatchPhase.aiThinking || MatchPhase.aiMoving:
        return [
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: s.canUndo && !s.undoBusy ? onUndo : null,
                  style: _compact,
                  child: s.undoBusy
                      ? SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2.2, color: t.accent),
                        )
                      : Text(undoLabel(context, undoLeft), maxLines: 1),
                ),
              ),
              if (onHint != null) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: s.phase == MatchPhase.humanMove && !s.hintBusy ? onHint : null,
                    style: _compact,
                    child: s.hintBusy
                        ? SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2.2, color: t.accent),
                          )
                        : Text(
                            hints > 0 && !unlockAll ? context.l10n.gameHintCount(hints) : context.l10n.gameHint,
                            maxLines: 1,
                          ),
                  ),
                ),
              ],
            ],
          ),
          if (onConfirm != null) ...[
            const SizedBox(height: 10),
            FilledButton(
              onPressed: s.canConfirm ? onConfirm : null,
              style: bigStyle,
              child: Text(context.l10n.gameDone),
            ),
          ],
        ];
      default:
        return [SizedBox(height: ui.button + 8)];
    }
  }
}

class _SquareButton extends StatelessWidget {
  const _SquareButton({required this.icon, required this.tooltip, required this.onTap});

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: t.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: SizedBox.square(dimension: 44, child: Icon(icon, color: t.text)),
        ),
      ),
    );
  }
}

/// Карточка игрока: цвет, имя, взятые фигуры; свой ход — рамкой.
class _PlayerCard extends StatelessWidget {
  const _PlayerCard({required this.state, required this.side, required this.name, required this.active, this.status});

  final MatchState state;
  final Side side;
  final String name;
  final bool active;
  final String? status;

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: active ? t.accentText : Colors.transparent, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _SideDot(side: side, size: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    status == null ? name : '$name · $status',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: body(15.5, weight: 800, color: t.text),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 20,
              child: Align(
                alignment: Alignment.centerLeft,
                child: _Captured(state: state, side: side),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Вдвоём за планшетом: у каждого игрока своя панель у своего края стола,
/// панель чёрных повёрнута к сидящему напротив.
class _DuoTable extends StatelessWidget {
  const _DuoTable({
    required this.state,
    required this.board,
    required this.ui,
    required this.onBack,
    required this.onMenu,
    required this.onUndo,
    required this.onConfirm,
  });

  final MatchState state;
  final Widget board;
  final UiScale ui;
  final VoidCallback? onBack;
  final void Function(Side side) onMenu;
  final VoidCallback onUndo;
  final VoidCallback? onConfirm;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        // Телефон: панели в две строки, иначе кнопки и сообщение не влезут.
        final compact = box.maxWidth < 600;
        Widget bar(Side side) => _DuoBar(
          side: side,
          state: state,
          ui: ui,
          compact: compact,
          onMenu: () => onMenu(side),
          onBack: side == Side.white ? onBack : null,
          onUndo: onUndo,
          onConfirm: onConfirm,
        );
        return Padding(
          padding: compact ? const EdgeInsets.fromLTRB(8, 6, 8, 6) : const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Column(
            children: [
              RotatedBox(quarterTurns: 2, child: bar(Side.black)),
              const SizedBox(height: 10),
              Expanded(child: board),
              const SizedBox(height: 10),
              bar(Side.white),
            ],
          ),
        );
      },
    );
  }
}

class _DuoBar extends StatelessWidget {
  const _DuoBar({
    required this.side,
    required this.state,
    required this.ui,
    required this.onMenu,
    required this.onBack,
    required this.onUndo,
    required this.onConfirm,
    this.compact = false,
  });

  final Side side;
  final MatchState state;
  final UiScale ui;
  final bool compact;
  final VoidCallback onMenu;
  final VoidCallback? onBack;
  final VoidCallback onUndo;
  final VoidCallback? onConfirm;

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    final s = state;
    final active = s.human == side && !s.isOver;
    final moving = s.phase == MatchPhase.humanMove;
    if (compact) return _compact(context, t, s, active, moving);
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: active ? 1 : 0.7,
      child: Container(
        height: ui.button + 18,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: active ? t.accentText : Colors.transparent, width: 2),
        ),
        child: Row(
          children: [
            if (onBack != null)
              IconButton(
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back_rounded),
                tooltip: context.l10n.gameToMenu,
              ),
            IconButton(
              onPressed: onMenu,
              icon: const Icon(Icons.more_vert_rounded),
              tooltip: context.l10n.gameMatchMenu,
            ),
            const ArmyToggle(size: 48, filled: false),
            const SizedBox(width: 6),
            _SideDot(side: side, size: 24),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                active ? '${sideName(context, side)} · ${context.l10n.gameStatusYourTurn}' : sideName(context, side),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: body(16, weight: 800, color: t.text),
              ),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: _Captured(state: s, side: side),
            ),
            Expanded(
              child: active
                  ? _MessageLine(state: s)
                  : Text(
                      context.l10n.gameWaiting,
                      textAlign: TextAlign.center,
                      style: body(13.5, color: t.textMuted),
                    ),
            ),
            if (active && moving) ...[
              OutlinedButton(onPressed: s.canUndo ? onUndo : null, child: Text(context.l10n.gameUndo)),
              if (onConfirm != null) ...[
                const SizedBox(width: 10),
                FilledButton(
                  onPressed: s.canConfirm ? onConfirm : null,
                  style: FilledButton.styleFrom(minimumSize: Size(150, ui.button)),
                  child: Text(context.l10n.gameDone),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  /// Телефон: имя, взятые и кнопки — строкой, сообщение — под ней.
  Widget _compact(BuildContext context, BoardTheme t, MatchState s, bool active, bool moving) {
    final l = context.l10n;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: active ? 1 : 0.7,
      child: Container(
        padding: const EdgeInsets.fromLTRB(4, 2, 8, 6),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: active ? t.accentText : Colors.transparent, width: 2),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                if (onBack != null)
                  IconButton(onPressed: onBack, icon: const Icon(Icons.arrow_back_rounded), tooltip: l.gameToMenu),
                IconButton(onPressed: onMenu, icon: const Icon(Icons.more_vert_rounded), tooltip: l.gameMatchMenu),
                const ArmyToggle(size: 40, filled: false),
                const SizedBox(width: 4),
                _SideDot(side: side, size: 18),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    sideName(context, side),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: body(15, weight: 800, color: t.text),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _Captured(state: s, side: side, size: 14),
                  ),
                ),
                if (active && moving) ...[
                  IconButton(
                    onPressed: s.canUndo ? onUndo : null,
                    icon: const Icon(Icons.undo_rounded),
                    tooltip: l.gameUndo,
                  ),
                  if (onConfirm != null)
                    FilledButton(onPressed: s.canConfirm ? onConfirm : null, child: Text(l.gameDone)),
                ],
              ],
            ),
            SizedBox(
              height: 22,
              child: active
                  ? _MessageLine(state: s)
                  : Text(
                      l.gameWaiting,
                      textAlign: TextAlign.center,
                      style: body(13, color: t.textMuted),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Подпись «Отменить»: с остатком бесплатных откатов, если лимит есть.
String undoLabel(BuildContext context, int? left) =>
    left == null || left == 0 ? context.l10n.gameUndo : context.l10n.gameUndoCount(left);
