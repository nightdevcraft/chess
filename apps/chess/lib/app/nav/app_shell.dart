import 'package:adaptive_nav/adaptive_nav.dart';
import 'package:chess/app/nav/app_nav.dart';
import 'package:chess/app/nav/app_route.dart';
import 'package:chess/app/nav/duo_frame.dart';
import 'package:chess/app/nav/section_hub.dart';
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
import 'package:flutter/gestures.dart' show HitTestResult;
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
///
/// [hub] — перенос раздела между меню и его веткой при смене раскладки
/// ([SectionHub]).
AdaptiveShellConfig<AppRoute> buildShellConfig({SectionHub? hub}) {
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
    // с 720 pt, слева, иначе — без панели. Наша панель широкая, с подписями
    // и счётчиками, и в системную колонку Duo (84 pt) не встаёт; колонка
    // остаётся системной, «Назад» в ней ставит сам пакет.
    chromeLayout: (window, padding, _) => showsShellRail(window.width, padding)
        ? ChromePlacement.left
        : ChromePlacement.bottom,
    railWidth: kRailWidth,
    // Полосу над панелью (под строкой статуса или часами) пакет красит сам —
    // по умолчанию цветом темы Material, и она выходила другого цвета.
    // Красим тем же, что и панель.
    rail: RailDecoration(backgroundColor: (context) => shellRailColor(BoardThemeScope.of(context))),
    // Системный «назад» в корне раздела ведёт в главное меню, а не закрывает
    // приложение. «Правила», открытые из настроек поверх них, закрываются
    // обычным «назад»: сначала снимаются экраны ветки.
    backToBranch: AppBranch.play,
    redirect: hub?.redirect,
    branchFadeDuration: const Duration(milliseconds: 180),
    // Повторное нажатие на текущий раздел панели ничего не делает — как до
    // 0.15: открытый урок, задача или партия не закрываются сами.
    reselect: BranchReselect.none,
    // Внутренний экран iPhone Duo в портрете: шапки — в строке статуса,
    // рядом с часами (их конец не заходит под часы, см. DuoPage).
    liftHeadersIntoStatusRow: true,
    // Партия — во весь экран: панель ей только мешает.
    showsChrome: (s) => s.active.top.route is! GameRoute,
    // На телефоне нижнего бара нет: вход в разделы — из главного меню.
    barBuilder: (_, _, _) => null,
    railBuilder: (context, active, onSelect) =>
        ShellRail(active: active, onSelect: onSelect),
  );
}

/// Страница маршрута. Экраны разделов не заходят под системную колонку
/// iPhone Duo: списки и сетки с собственными полями (коллекция, статистика,
/// уроки) отступ сбоку сами не берут, и без этого уходили под неё. Шапка
/// внутри тоже отступает — фон у неё тот же, что у шелла под колонкой.
/// Отступов сбоку нет больше нигде (обычный iPhone и Android-телефон в
/// портрете, планшеты, Mac), и там ничего не меняется. Партия считает
/// безопасную зону сама.
///
/// На iPhone Duo ещё два общих правила ([DuoPage]).
///
/// Главный экран, как и партия, без этой обёртки: у него фон набора
/// ([Backdrop]) — он должен заходить под колонку, — а безопасную зону экран
/// берёт сам, внутри фона.
Widget buildRoutePage(AppRoute route) => switch (route) {
      GameRoute() => DuoPage(keepBottomPadding: true, child: _page(route)),
      LessonRoute() || PuzzleRoute() => DuoPage(
          keepBottomPadding: true,
          child: SafeArea(top: false, bottom: false, child: _page(route)),
        ),
      HomeRoute() => DuoPage(child: _page(route)),
      _ => DuoPage(child: SafeArea(top: false, bottom: false, child: _page(route))),
    };

/// Общие правила страницы на iPhone Duo; на остальных устройствах ничего не
/// меняет.
///
/// * Шапка в строке статуса: конец её действий не заходит под часы —
///   отступ справа шириной [StatusRowScope.trailingReserveOf], как просит
///   пакет, у всех `AppBar` сразу.
/// * Полоса «домой»: страницы разделов её не обходят пустой полосой —
///   списки прокручиваются под неё ([DuoLayout.scrollEnd] — их нижнее
///   поле), кнопки внизу экрана встают над ней сами ([DuoLayout.homeInset]).
///   Партия считает её сама.
/// * Нажатие на строку статуса прокручивает список страницы наверх
///   ([DuoStatusBarTap]).
class DuoPage extends StatelessWidget {
  const DuoPage({super.key, required this.child, this.keepBottomPadding = false});

  final Widget child;
  final bool keepBottomPadding;

  /// Обёртки одни и те же в любой позе и на любом устройстве — меняются
  /// только их значения. Иначе при повороте внутреннего экрана Duo (резерв
  /// под часы есть только в портрете) или при складывании дерево страницы
  /// менялось, экран создавался заново и партия начиналась сначала.
  @override
  Widget build(BuildContext context) {
    final duo = DuoLayout.of(context);
    final theme = Theme.of(context);
    final reserve = duo.duo ? DuoLayout.statusReserveOf(context) : 0.0;
    final mq = MediaQuery.of(context);
    return Theme(
      data: reserve > 0
          ? theme.copyWith(
              appBarTheme: theme.appBarTheme.copyWith(actionsPadding: EdgeInsets.only(right: reserve)),
            )
          : theme,
      child: MediaQuery(
        data: duo.duo && !keepBottomPadding ? mq.removePadding(removeBottom: true) : mq,
        child: DuoStatusBarTap(child: child),
      ),
    );
  }
}

/// Нажатие на строку статуса на iPhone Duo: список страницы — наверх, как
/// на любом iPhone.
///
/// Обычно это делает [Scaffold]: iOS сообщает о нажатии, и откликается тот
/// `Scaffold`, который виден в точке (0, 0) окна под строкой статуса. На
/// Duo такого нет: где шапка поднята в строку статуса или строки статуса над страницей
/// нет (внешний экран, колонка), у `Scaffold` нет верхнего отступа. Поэтому
/// здесь — то же правило иначе: откликается страница, которая сейчас
/// сверху своего навигатора и видна в своей середине (не под листом, не в
/// скрытой ветке, не за краем). Прокручивается её основной список
/// ([PrimaryScrollController] маршрута) — так же, как у `Scaffold`.
///
/// На остальных устройствах ничего не делает: там работает `Scaffold`.
class DuoStatusBarTap extends StatefulWidget {
  const DuoStatusBarTap({super.key, required this.child});

  final Widget child;

  @override
  State<DuoStatusBarTap> createState() => _DuoStatusBarTapState();
}

class _DuoStatusBarTapState extends State<DuoStatusBarTap> with WidgetsBindingObserver {
  final _probe = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void handleStatusBarTap() {
    if (!mounted || !DuoLayout.of(context).duo) return;
    if (!(ModalRoute.isCurrentOf(context) ?? true) || !TickerMode.valuesOf(context).enabled) return;
    if (!_visible()) return;
    final controller = PrimaryScrollController.maybeOf(context);
    if (controller == null || !controller.hasClients) return;
    controller.animateTo(0, duration: const Duration(milliseconds: 1000), curve: Curves.easeOutCirc);
  }

  /// Страница видна в своей середине: ничего непрозрачного поверх, она на
  /// экране.
  bool _visible() {
    final box = _probe.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize || box.size.isEmpty) return false;
    final result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(result, box.localToGlobal(box.size.center(Offset.zero)), View.of(context).viewId);
    return result.path.any((e) => e.target == box);
  }

  @override
  Widget build(BuildContext context) =>
      MetaData(key: _probe, behavior: HitTestBehavior.translucent, child: widget.child);
}

/// Экраны разделов — под [ScreenToolbar]: на iPhone Duo «В меню» корня
/// раздела встаёт в системную колонку (вложенным экранам «Назад» туда ставит
/// сам пакет). Меню и партия описывают свои кнопки сами.
Widget _page(AppRoute route) => switch (route) {
      HomeRoute() || GameRoute() => _screen(route),
      _ => ScreenToolbar(builder: (context, vertical) => ToolbarVertical(vertical: vertical, child: _screen(route))),
    };

Widget _screen(AppRoute route) => switch (route) {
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
        color: shellRailColor(t),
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

/// Цвет боковой панели разделов — и её самой, и полосы над ней.
Color shellRailColor(BoardTheme t) => Color.alphaBlend(t.surface.withValues(alpha: 0.45), t.background);
