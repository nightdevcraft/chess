import 'package:adaptive_nav/adaptive_nav.dart';
import 'package:chess/app/nav/app_nav.dart';
import 'package:chess/app/nav/app_route.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Разделы поверх меню на iPhone.
///
/// На телефоне разделы — ветки роутера, и меню открывало их переключением
/// ветки (`goBranch`, растворение). Под корнем ветки в её навигаторе ничего
/// нет, и системному свайпу «назад» на iOS возвращаться некуда: он работает
/// только между экранами одного навигатора. На Android это не видно —
/// системный «назад» в корне раздела ведёт в меню через
/// [AdaptiveShellConfig.backToBranch].
///
/// Поэтому на iOS в телефонной раскладке раздел кладётся поверх меню в ветку
/// «Играть» обычным push с системным переходом — и свайп от левого края
/// возвращает в меню, как в любом приложении iPhone. Android и Mac
/// открывают разделы веткой, как раньше.
///
/// Раскладка может смениться при открытом разделе: раскрыли iPhone Duo,
/// повернули iPad, изменили окно iPad. Тогда [SectionHub] переносит раздел:
/// в широкой раскладке — из ветки «Играть» в его ветку (панель отмечает
/// раздел, а «Играть» снова показывает меню), в телефонной на iOS — из ветки
/// раздела поверх меню. Экраны со своим ходом дела (партия, урок, задача)
/// не переносятся никогда: на новом месте экран создаётся заново, и партия
/// началась бы сначала. Перенос ждёт, пока такой экран закроют.
bool sectionsPushOverMenu(BuildContext context) =>
    defaultTargetPlatform == TargetPlatform.iOS && !isWideShell(context);

/// Ветка раздела, если [route] — корень раздела (не меню), иначе `null`.
int? sectionBranchOf(AppRoute route) {
  if (route is HomeRoute) return null;
  final i = kBranchRoots.indexOf(route);
  return i < 0 ? null : i;
}

/// Экран, который нельзя создать заново без потери хода дела.
bool _keepsWork(NavEntry<AppRoute> e) =>
    e.route is GameRoute || e.route is LessonRoute || e.route is PuzzleRoute;

/// Раздел поверх меню: корень раздела вторым в ветке «Играть».
///
/// `true` для экрана [context], если это он, — его «назад» в шапке ведёт в
/// меню снятием экрана, а не переключением ветки.
bool isSectionOverMenu(BuildContext context, AdaptiveRouterDelegate<AppRoute> nav) {
  final page = ModalRoute.of(context)?.settings;
  if (page is! Page<Object?>) return false;
  final entries = nav.state.branches[AppBranch.play].entries;
  return entries.length > 1 && entries[1].pageKey == page.key && sectionBranchOf(entries[1].route) != null;
}

/// Перенос раздела между веткой «Играть» и своей веткой при смене раскладки.
/// Подключается к роутеру как `redirect`; раскладку сообщает
/// [SectionHubSync].
class SectionHub {
  /// Широкая раскладка (панель). `null` — ещё не известна.
  bool? wide;

  /// Тот же [s], если переносить нечего (роутер тогда не будит слушателей).
  NavState<AppRoute> redirect(NavState<AppRoute> s) {
    final w = wide;
    if (w == null) return s;
    return w ? _toBranch(s) : _toMenu(s);
  }

  /// Широкая раскладка: раздел из ветки «Играть» — в свою ветку.
  NavState<AppRoute> _toBranch(NavState<AppRoute> s) {
    final play = s.branches[AppBranch.play].entries;
    final at = play.indexWhere((e) => sectionBranchOf(e.route) != null, 1);
    if (at < 0) return s;
    final moved = play.sublist(at);
    if (moved.any(_keepsWork)) return s;
    final branch = sectionBranchOf(play[at].route)!;
    // Корень ветки остаётся своим (тот же экран в её навигаторе); над ним —
    // то, что было открыто над разделом (правила из настроек).
    var next = s
        .withBranch(AppBranch.play, BranchStack<AppRoute>(play.sublist(0, at)))
        .withBranch(branch, BranchStack<AppRoute>([s.branches[branch].root, ...moved.skip(1)]));
    if (s.activeBranch == AppBranch.play) next = next.copyWith(activeBranch: branch);
    return next;
  }

  /// Телефонная раскладка на iOS: открытый веткой раздел — поверх меню, если
  /// в нём только корень, а над меню ничего нет.
  NavState<AppRoute> _toMenu(NavState<AppRoute> s) {
    if (defaultTargetPlatform != TargetPlatform.iOS) return s;
    final branch = s.activeBranch;
    if (branch == AppBranch.play) return s;
    final stack = s.branches[branch];
    if (stack.entries.length != 1 || s.branches[AppBranch.play].entries.length != 1) return s;
    return s
        .withBranch(AppBranch.play, BranchStack<AppRoute>([s.branches[AppBranch.play].root, stack.root]))
        .withBranch(branch, BranchStack<AppRoute>([
          NavEntry<AppRoute>(route: kBranchRoots[branch], transition: AppTransition.platform),
        ]))
        .copyWith(activeBranch: AppBranch.play);
  }
}

/// Сообщает [SectionHub] раскладку и просит роутер пересмотреть стек, когда
/// меняется раскладка или стек (перенос, отложенный до закрытия партии).
class SectionHubSync extends StatefulWidget {
  const SectionHubSync({super.key, required this.nav, required this.hub, required this.child});

  final AdaptiveRouterDelegate<AppRoute> nav;
  final SectionHub hub;
  final Widget child;

  @override
  State<SectionHubSync> createState() => _SectionHubSyncState();
}

class _SectionHubSyncState extends State<SectionHubSync> {
  bool _scheduled = false;

  @override
  void initState() {
    super.initState();
    widget.nav.addListener(_schedule);
  }

  @override
  void didUpdateWidget(SectionHubSync old) {
    super.didUpdateWidget(old);
    if (old.nav != widget.nav) {
      old.nav.removeListener(_schedule);
      widget.nav.addListener(_schedule);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final wide = isWideShell(context);
    if (wide == widget.hub.wide) return;
    widget.hub.wide = wide;
    _schedule();
  }

  @override
  void dispose() {
    widget.nav.removeListener(_schedule);
    super.dispose();
  }

  /// После кадра: не менять стек посреди уведомления роутера и сборки.
  void _schedule() {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (mounted) widget.nav.reevaluate();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
