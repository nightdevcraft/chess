import 'package:adaptive_nav/adaptive_nav.dart' show AdaptiveRouterDelegate, PaneToolbar, PaneToolbarItem;
import 'package:chess/app/backdrop.dart';
import 'package:chess/app/nav/app_nav.dart';
import 'package:chess/app/nav/app_route.dart';
import 'package:chess/app/nav/duo_frame.dart';
import 'package:chess/app/theme.dart';
import 'package:chess/app/widgets.dart';
import 'package:chess/core/remote_config/app_update.dart';
import 'package:chess/features/board/board_theme.dart';
import 'package:chess/features/content/tips.dart';
import 'package:chess/features/events/event_card.dart';
import 'package:chess/features/game/abandon.dart';
import 'package:chess/features/game/game_screen.dart';
import 'package:chess/features/game/match_store.dart';
import 'package:chess/features/menu/daily_reward.dart';
import 'package:chess/features/menu/home_list.dart';
import 'package:chess/features/menu/pack_offer.dart';
import 'package:chess/features/menu/play_home.dart';
import 'package:chess/features/menu/update_banner.dart';
import 'package:chess/features/progress/progress.dart';
import 'package:chess/features/progress/progress_provider.dart';
import 'package:chess/features/progress/sticker_image.dart';
import 'package:chess/features/progress/styles_catalog.dart';
import 'package:chess/features/progress/styles_screen.dart';
import 'package:chess/features/settings/game_settings.dart';
import 'package:chess/features/tutorial/lessons.dart';
import 'package:chess/l10n/l10n.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Главная: на телефоне — меню-хаб, на планшете и десктопе — экран «Играть»
/// рядом с боковой панелью.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      isWideShell(context) ? const PlayHome() : const MenuScreen();
}

/// Награда дня сама — один раз за запуск, не на самом первом.
bool _dailyShownThisRun = false;

Future<bool> maybeShowDaily(BuildContext context, WidgetRef ref) async {
  if (_dailyShownThisRun || !context.mounted) return false;
  final p = ref.read(progressProvider);
  // Первый запуск — сначала обучение, награда подождёт до второй партии.
  if (p.played == 0 && !p.tutorialDone) return false;
  if (!p.daily(DateTime.now()).available) return false;
  _dailyShownThisRun = true;
  await showDailyReward(context, ref);
  return true;
}

class MenuScreen extends ConsumerStatefulWidget {
  const MenuScreen({super.key});

  @override
  ConsumerState<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends ConsumerState<MenuScreen> {
  AdaptiveRouterDelegate<AppRoute>? _nav;
  bool _atHome = false;
  bool _pendingPrompt = false;
  bool _promptScheduled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nav = AppNav.maybeOf(context);
    if (_nav != nav) {
      _nav?.removeListener(_onNavigation);
      _nav = nav;
      _nav?.addListener(_onNavigation);
    }
    // Modal routes don't change the delegate's stack. Recheck a pending
    // prompt when this route regains focus.
    _onNavigation();
  }

  @override
  void dispose() {
    _nav?.removeListener(_onNavigation);
    super.dispose();
  }

  void _onNavigation() {
    final current = ModalRoute.isCurrentOf(context) == true;
    final navState = _nav?.state;
    final atHome = navState == null
        ? current
        : navState.activeBranch == AppBranch.play && navState.active.top.route is HomeRoute;
    if (_atHome != atHome) {
      _atHome = atHome;
      _pendingPrompt = atHome;
    }
    if (!_pendingPrompt || !current || _promptScheduled) return;
    _promptScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _promptScheduled = false;
      if (mounted) _showHomePrompt();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  bool get _menuIsCurrent =>
      _atHome && ModalRoute.of(context)?.isCurrent == true &&
      (_nav == null || !Navigator.of(context, rootNavigator: true).canPop());

  Future<void> _showHomePrompt() async {
    if (!_pendingPrompt || !_menuIsCurrent) return;
    _pendingPrompt = false;
    if (ref.read(packOfferPolicyProvider).takeReviewDeferral()) return;
    if (await maybeShowDaily(context, ref) || !mounted || !_menuIsCurrent) return;
    if (await maybeShowPackOffer(context, ref) && mounted && _menuIsCurrent) {
      ref.read(packTabRequestProvider.notifier).openPacks();
      _section(AppBranch.styles);
    }
  }

  Future<void> _game(MatchStart start) async {
    if (!await confirmAbandon(context, ref, start) || !mounted) return;
    await navOf(context).push(GameRoute(start));
    if (mounted) setState(() {});
  }

  void _section(int branch) => navOf(context).open(branch);

  Future<void> _play() async {
    final choice = await showAdaptiveSheet<Object>(
      context: context,
      scrollControlled: true,
      builder: (context, _) => const _LevelPicker(),
    );
    if (choice == null || !mounted) return;
    if (choice == _duo) {
      await _game(const NewMatch(BotLevel.amateur, duo: true));
      return;
    }
    final level = choice as BotLevel;
    ref.read(gameSettingsProvider.notifier).update((s) => s.copyWith(level: level));
    await _game(NewMatch(level));
  }

  /// Шапка меню описана через [PaneToolbar], как у остальных экранов: на
  /// iPhone Duo шестерёнка настроек стоит в системной колонке, а где колонки
  /// нет (внутренний экран в портрете) — в шапке. На остальных устройствах
  /// шапка прежняя.
  @override
  Widget build(BuildContext context) => PaneToolbar(
    groups: [
      [
        PaneToolbarItem(
          icon: Icons.settings_outlined,
          label: context.l10n.menuSettings,
          onPressed: () => _section(AppBranch.settings),
        ),
      ],
    ],
    builder: (context, toolbar) => _menu(context, settingsInHeader: !toolbar.isVertical),
  );

  Widget _menu(BuildContext context, {required bool settingsInHeader}) {
    final t = BoardThemeScope.of(context);
    final l = context.l10n;
    final ui = uiScaleOf(ref);
    final reserve = DuoLayout.statusReserveOf(context);
    final progress = ref.watch(progressProvider);
    ref.watch(savedMatchesTickProvider);
    final hasSaved = ref.watch(matchStoreProvider).load() != null;
    final hasDuo = ref.watch(duoMatchStoreProvider).load() != null;
    final daily = progress.daily(DateTime.now());
    final tip = tipOfDay().of(context);
    final firstRun = kCourseReady && progress.played == 0 && !progress.tutorialDone;
    return Scaffold(
      body: Backdrop(
        child: SafeArea(
        bottom: false,
        child: HomeList(
          padding: EdgeInsets.fromLTRB(20, 24, 20, DuoLayout.scrollEnd(context, 24)),
          children: [
            Row(
              children: [
                ThemeSwatch(theme: t, size: 48),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l.menuTitle, style: headline(t, 30, color: t.text)),
                      Text(l.menuSubtitle,
                          style: body(ui.small, weight: 600, color: t.textMuted)),
                    ],
                  ),
                ),
                if (settingsInHeader) ...[
                  IconButton(
                    onPressed: () => _section(AppBranch.settings),
                    icon: Icon(Icons.settings_outlined, size: ui.icon),
                    tooltip: l.menuSettings,
                  ),
                  // Шапка в строке статуса (iPhone Duo): шестерёнка — не под часами.
                  if (reserve > 0) SizedBox(width: reserve),
                ],
              ],
            ),
            const SizedBox(height: 16),
            if (daily.available) ...[
              Panel(
                onTap: () => showDailyReward(context, ref),
                child: Row(
                  children: [
                    Icon(Icons.card_giftcard_rounded, color: t.accentText),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(l.menuDailyWaiting(daily.day),
                          style: body(ui.text, weight: 700, color: t.text)),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (firstRun) ...[
              Panel(
                color: t.accentText.withValues(alpha: 0.14),
                onTap: () => _section(AppBranch.tutorial),
                child: Row(
                  children: [
                    Icon(Icons.school_outlined, color: t.accentText, size: 32),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l.menuFirstTimeTitle, style: body(ui.text + 1, weight: 800, color: t.text)),
                          Text(l.menuFirstTimeBody,
                              style: body(ui.small, color: t.textMuted)),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: t.textMuted),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],
            if (hasSaved) ...[
              FilledButton(
                onPressed: () => _game(const ResumeMatch()),
                child: Text(l.menuContinueGame),
              ),
              const SizedBox(height: 10),
              OutlinedButton(onPressed: _play, child: Text(l.menuNewGame)),
            ] else
              FilledButton(onPressed: _play, child: Text(l.menuPlay)),
            if (hasDuo) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => _game(const ResumeMatch(duo: true)),
                icon: const Icon(Icons.people_outline_rounded),
                label: Text(l.menuContinueDuo),
              ),
            ],
            if (ref.watch(activeSeasonProvider) != null) ...[
              const SizedBox(height: 20),
              EventCard(textSize: ui.text, smallSize: ui.small),
            ],
            const SizedBox(height: 20),
            // Плашка обновления — над разделами.
            if (ref.watch(updateBannerProvider) != null) ...[const UpdateBanner(), const SizedBox(height: 16)],
            GridView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                mainAxisExtent: ui.large ? 124 : 108,
              ),
              children: [
                _Tile(
                  icon: Icons.school_outlined,
                  title: l.menuTutorial,
                  subtitle: progress.tutorialDone ? l.menuTutorialDone : l.menuTutorialLessons(kLessons.length),
                  onTap: () => _section(AppBranch.tutorial),
                ),
                _Tile(
                  icon: Icons.extension_outlined,
                  title: l.menuPuzzles,
                  subtitle: l.menuPuzzlesSolved(progress.puzzlesSolved.length),
                  onTap: () => _section(AppBranch.puzzles),
                ),
                _Tile(
                  icon: Icons.emoji_events_outlined,
                  title: l.menuTournament,
                  subtitle: tournamentLine(l, progress),
                  onTap: () => _section(AppBranch.tournament),
                ),
                _Tile(
                  icon: Icons.palette_outlined,
                  title: l.menuStyles,
                  subtitle: l.menuStylesCount(
                    ref.watch(ownedItemsProvider).length,
                    kCollection.length,
                  ),
                  onTap: () => _section(AppBranch.styles),
                ),
                _Tile(
                  icon: Icons.insights_outlined,
                  title: l.menuStats,
                  subtitle: l.menuRating(progress.rating.round()),
                  onTap: () => _section(AppBranch.stats),
                ),
                _Tile(
                  icon: Icons.menu_book_outlined,
                  title: l.menuRules,
                  subtitle: l.menuRulesSubtitle,
                  onTap: () => _section(AppBranch.rules),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TipOfDay(tip: tip, textSize: ui.text, labelSize: ui.small),
          ],
        ),
      ),
      ),
    );
  }
}

/// Строка турнира для плитки меню.
String tournamentLine(AppLocalizations l, Progress p) {
  final tt = p.tournament;
  if (tt == null || tt.week != weekId(DateTime.now())) return l.menuTournamentNewWeek;
  if (tt.won) return tt.claimed ? l.menuTournamentWon : l.menuTournamentClaim;
  if (tt.finished) return l.menuTournamentFailed;
  return l.menuTournamentProgress(tt.wins, tt.played);
}

class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.title, required this.subtitle, required this.onTap});

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    return Panel(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Icon(icon, color: t.accentText),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: body(15, weight: 800, color: t.text), maxLines: 1, overflow: TextOverflow.ellipsis),
              Text(subtitle, style: body(12.5, color: t.textMuted), maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ),
        ],
      ),
    );
  }
}

/// Выбор «вдвоём» в листе новой партии.
const Object _duo = 'duo';

/// Название уровня компьютера: Новичок / Любитель / Мастер.
String levelTitle(AppLocalizations l, BotLevel level) => switch (level) {
      BotLevel.novice => l.menuLevelNovice,
      BotLevel.amateur => l.menuLevelAmateur,
      BotLevel.master => l.menuLevelMaster,
    };

/// Описание уровня компьютера в выборе новой партии.
String levelAbout(AppLocalizations l, BotLevel level) => switch (level) {
      BotLevel.novice => l.menuLevelNoviceAbout,
      BotLevel.amateur => l.menuLevelAmateurAbout,
      BotLevel.master => l.menuLevelMasterAbout,
    };

String sideAbout(AppLocalizations l, String side) => switch (side) {
      'white' => l.menuSideWhiteAbout,
      'black' => l.menuSideBlackAbout,
      _ => l.menuSideRandomAbout,
    };

class _LevelPicker extends ConsumerWidget {
  const _LevelPicker();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = BoardThemeScope.of(context);
    final p = ref.watch(progressProvider);
    final current = ref.watch(gameSettingsProvider.select((s) => s.level));
    final side = ref.watch(gameSettingsProvider.select((s) => s.sideChoice));
    final l10n = context.l10n;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
              child: Text(l10n.menuNewGame, style: display(20, color: t.text)),
            ),
            SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'white', label: Text(l10n.menuSideWhite)),
                ButtonSegment(value: 'random', label: Text(l10n.menuSideRandom)),
                ButtonSegment(value: 'black', label: Text(l10n.menuSideBlack)),
              ],
              selected: {side},
              showSelectedIcon: false,
              onSelectionChanged: (v) => ref
                  .read(gameSettingsProvider.notifier)
                  .update((s) => s.copyWith(sideChoice: v.first)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 12),
              child: Text(
                sideAbout(l10n, side),
                style: body(13, color: t.textMuted),
              ),
            ),
            for (final l in BotLevel.values) ...[
              Panel(
                color: l == current ? t.accentText.withValues(alpha: 0.14) : null,
                onTap: () => Navigator.pop(context, l),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(levelTitle(l10n, l), style: body(16, weight: 800, color: t.text)),
                          const SizedBox(height: 2),
                          Text(levelAbout(l10n, l), style: body(13, color: t.textMuted)),
                        ],
                      ),
                    ),
                    Text(
                      '${p.stats(l).wins}:${p.stats(l).losses}',
                      style: body(14, weight: 700, color: t.textMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
            Panel(
              onTap: () => Navigator.pop(context, _duo),
              child: Row(
                children: [
                  Icon(Icons.people_outline_rounded, color: t.accentText),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l10n.menuDuo, style: body(16, weight: 800, color: t.text)),
                        const SizedBox(height: 2),
                        Text(l10n.menuDuoAbout,
                            style: body(13, color: t.textMuted)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// «Совет дня» с персонажем. Единственное место главного экрана, где он
/// есть: сбоку от совета и небольшой, чтобы не мозолить глаза. Берётся один
/// из открытых «думающих» стикеров, по дню; «Привет!» открыт всегда.
class TipOfDay extends ConsumerWidget {
  const TipOfDay({super.key, required this.tip, this.textSize = 15, this.labelSize = 13});

  final String tip;
  final double textSize;
  final double labelSize;

  static const _candidates = [
    'sticker.04_thinking',
    'sticker.17_calc',
    'sticker.15_notation',
    'sticker.18_luck',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = BoardThemeScope.of(context);
    final owned = ref.watch(ownedItemsProvider);
    final pool = [
      for (final id in _candidates)
        if (owned.contains(id)) id,
    ];
    final id = pool.isEmpty ? 'sticker.01_hi' : pool[DateTime.now().day % pool.length];
    final sticker = collectionItem(id)!;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox.square(dimension: 72, child: StickerImage(sticker)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.l10n.menuTipOfDay, style: body(labelSize, weight: 800, color: t.textMuted)),
              const SizedBox(height: 4),
              Text(tip, style: body(textSize, color: t.text).copyWith(height: 1.4)),
            ],
          ),
        ),
      ],
    );
  }
}
