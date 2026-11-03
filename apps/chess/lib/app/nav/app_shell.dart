import 'package:adaptive_nav/adaptive_nav.dart';
import 'package:chess/app/nav/app_nav.dart';
import 'package:chess/app/nav/app_route.dart';
import 'package:chess/app/theme.dart';
import 'package:chess/app/widgets.dart';
import 'package:chess/features/board/board_theme.dart';
import 'package:chess/features/game/game_screen.dart';
import 'package:chess/features/menu/menu_screen.dart';
import 'package:chess/features/progress/progress.dart';
import 'package:chess/features/progress/progress_provider.dart';
import 'package:chess/features/progress/stats_screen.dart';
import 'package:chess/features/progress/styles_catalog.dart';
import 'package:chess/features/progress/styles_screen.dart';
import 'package:chess/features/progress/tournament_screen.dart';
import 'package:chess/features/puzzles/puzzles_screen.dart';
import 'package:chess/features/settings/rules_screen.dart';
import 'package:chess/features/settings/settings_screen.dart';
import 'package:chess/features/tutorial/lessons.dart';
import 'package:chess/features/tutorial/tutorial_screen.dart';
import 'package:chess/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Стартовое состояние: у каждой ветки — свой корень.
NavState<AppRoute> buildInitialNavState() => NavState<AppRoute>(
      activeBranch: AppBranch.play,
      branches: [
        for (final root in kBranchRoots)
          BranchStack<AppRoute>([
            NavEntry<AppRoute>(route: root, transition: AppTransition.platform),
          ]),
      ],
    );

/// Раскладки:
/// * телефон (< 720 pt) — без панели: главное меню-хаб, разделы открываются
///   из него и возвращаются в него;
/// * планшет и окно macOS — боковая панель с разделами, партия — на весь
///   экран поверх панели.
AdaptiveShellConfig<AppRoute> buildShellConfig() {
  BranchConfig<AppRoute> branch(String id, IconData icon, String label) =>
      BranchConfig<AppRoute>(
        id: id,
        icon: icon,
        label: label,
        pageBuilder: buildRoutePage,
      );
  return AdaptiveShellConfig<AppRoute>(
    branches: [
      for (final d in kRailDestinations) branch(d.id, d.icon, d.label),
    ],
    // Своя граница вместо пакетной (600 pt и правила iPhone Duo): панель —
    // с 720 pt, слева, иначе — без панели.
    chromeLayout: (window, padding, _) => showsShellRail(window.width, padding)
        ? ChromePlacement.left
        : ChromePlacement.bottom,
    railWidth: kRailWidth,
    // Системный «назад» в корне раздела ведёт в главное меню, а не закрывает
    // приложение. «Правила», открытые из настроек поверх них, закрываются
    // обычным «назад»: сначала снимаются экраны ветки.
    backToBranch: AppBranch.play,
    branchFadeDuration: const Duration(milliseconds: 180),
    // Повторное нажатие на текущий раздел панели ничего не делает — как до
    // 0.15: открытый урок, задача или партия не закрываются сами.
    reselect: BranchReselect.none,
    // Партия — во весь экран: панель ей только мешает.
    showsChrome: (s) => s.active.top.route is! GameRoute,
    // На телефоне нижнего бара нет: вход в разделы — из главного меню.
    barBuilder: (_, _, _) => null,
    railBuilder: (context, active, onSelect) =>
        ShellRail(active: active, onSelect: onSelect),
  );
}

Widget buildRoutePage(AppRoute route) => switch (route) {
      HomeRoute() => const HomeScreen(),
      TutorialRoute() => const TutorialScreen(),
      LessonRoute(:final index) => LessonScreen(index: index),
      PuzzlesRoute() => const PuzzlesScreen(),
      PuzzleRoute(:final index) => PuzzleByIndex(index: index),
      TournamentRoute() => const TournamentScreen(),
      StylesRoute() => const StylesScreen(),
      StatsRoute() => const StatsScreen(),
      RulesRoute() => const RulesScreen(),
      SettingsRoute() => const SettingsScreen(),
      GameRoute(:final start) => GameScreen(start: start),
    };

@immutable
final class RailDestination {
  const RailDestination(this.branch, this.id, this.icon, this.label);

  final int branch;
  final String id;
  final IconData icon;

  /// Русская подпись для семантики пакета ([BranchConfig.label]): там нет
  /// контекста. На экране — [title].
  final String label;

  /// Подпись раздела на языке интерфейса.
  String title(AppLocalizations l) => switch (branch) {
        AppBranch.play => l.navPlay,
        AppBranch.tutorial => l.navTutorial,
        AppBranch.puzzles => l.navPuzzles,
        AppBranch.tournament => l.navTournament,
        AppBranch.styles => l.navStyles,
        AppBranch.stats => l.navStats,
        AppBranch.rules => l.navRules,
        AppBranch.settings => l.navSettings,
        _ => label,
      };
}

const List<RailDestination> kRailDestinations = [
  RailDestination(AppBranch.play, 'play', Icons.casino_outlined, 'Играть'),
  RailDestination(AppBranch.tutorial, 'tutorial', Icons.school_outlined, 'Обучение'),
  RailDestination(AppBranch.puzzles, 'puzzles', Icons.extension_outlined, 'Задачи'),
  RailDestination(AppBranch.tournament, 'tournament', Icons.emoji_events_outlined, 'Турнир недели'),
  RailDestination(AppBranch.styles, 'styles', Icons.palette_outlined, 'Коллекция'),
  RailDestination(AppBranch.stats, 'stats', Icons.insights_outlined, 'Статистика'),
  RailDestination(AppBranch.rules, 'rules', Icons.menu_book_outlined, 'Правила'),
  RailDestination(AppBranch.settings, 'settings', Icons.settings_outlined, 'Настройки'),
];

/// Боковая панель: разделы с подписями и счётчиками, настройки — внизу.
/// Ширина ровно [kRailWidth] — от неё пакет считает панели.
class ShellRail extends ConsumerWidget {
  const ShellRail({super.key, required this.active, required this.onSelect});

  final int active;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = BoardThemeScope.of(context);
    // Панель видна всегда — пересобираем её, только когда меняются сами
    // подписи, а не на каждое изменение прогресса.
    final (tutorialDone, puzzles, tournament, rating) = ref.watch(progressProvider.select(
      (p) => (p.tutorialDone, p.puzzlesSolved.length, tournamentBadge(p), p.rating.round()),
    ));
    final owned = ref.watch(ownedItemsProvider.select((o) => o.length));
    final l = context.l10n;
    String badge(int branch) => switch (branch) {
          AppBranch.tutorial => tutorialDone ? '✓' : '${kLessons.length}',
          AppBranch.puzzles => '$puzzles',
          AppBranch.tournament => tournament,
          AppBranch.styles => '$owned/${kCollection.length}',
          AppBranch.stats => '$rating',
          _ => '',
        };
    Widget item(RailDestination d) => _RailItem(
          icon: d.icon,
          label: d.title(l),
          badge: badge(d.branch),
          selected: d.branch == active,
          onTap: () => onSelect(d.branch),
        );
    return SizedBox(
      width: kRailWidth,
      child: ColoredBox(
        color: Color.alphaBlend(t.surface.withValues(alpha: 0.45), t.background),
        child: SafeArea(
          right: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 20, 14, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 0, 6, 18),
                  child: Row(
                    children: [
                      ThemeSwatch(theme: t, size: 38),
                      const SizedBox(width: 12),
                      Text(l.menuTitle, style: display(21, color: t.text)),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      for (final d in kRailDestinations)
                        if (d.branch != AppBranch.settings)
                          Padding(padding: const EdgeInsets.only(bottom: 4), child: item(d)),
                    ],
                  ),
                ),
                item(kRailDestinations.last),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String tournamentBadge(Progress p) {
  final tt = p.tournament;
  if (tt == null || tt.week != weekId(DateTime.now())) return '';
  if (tt.won) return tt.claimed ? '✓' : '!';
  return '${tt.played}/${Tournament.games}';
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    required this.icon,
    required this.label,
    required this.badge,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String badge;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? t.accentText.withValues(alpha: 0.14) : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Icon(icon, size: 22, color: selected ? t.accentText : t.textMuted),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: body(15, weight: selected ? 800 : 600, color: selected ? t.text : t.textMuted),
                    ),
                  ),
                  if (badge.isNotEmpty)
                    Text(badge, style: body(12, weight: 700, color: t.textMuted)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
