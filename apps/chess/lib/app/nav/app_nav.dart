import 'dart:async';

import 'package:adaptive_nav/adaptive_nav.dart';
import 'package:chess/app/nav/app_route.dart';
import 'package:chess/app/nav/app_shell.dart';
import 'package:chess/app/nav/section_hub.dart';
import 'package:chess/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// Боковая панель — с 720 pt: планшеты в любой ориентации и окно macOS.
/// Телефон (в том числе большой) остаётся с главным меню-хабом.
bool showsShellRail(double width, EdgeInsets padding) =>
    width - padding.horizontal >= 720;

/// Та же правда, что у пакета: экраны не считают раскладку заново.
bool isWideShell(BuildContext context) => showsShellRail(
      MediaQuery.sizeOf(context).width,
      MediaQuery.paddingOf(context),
    );

/// Ширина боковой панели с подписями. Пакет считает панели от этого числа,
/// поэтому виджет панели ровно такой ширины.
const double kRailWidth = 232;

/// Доступ к делегату из экранов.
class AppNav extends InheritedWidget {
  const AppNav({super.key, required this.delegate, required super.child});

  final AdaptiveRouterDelegate<AppRoute> delegate;

  static AdaptiveRouterDelegate<AppRoute>? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppNav>()?.delegate;

  @override
  bool updateShouldNotify(AppNav oldWidget) => oldWidget.delegate != delegate;
}

/// Переходы для экранов. В приложении — через делегат; в тестах и превью без
/// шелла — обычным `Navigator`, чтобы экраны работали где угодно.
abstract interface class AppNavigator {
  Future<Object?> push(AppRoute route);
  Future<void> replace(AppRoute route);
  Future<bool> pop();

  /// Раздел: в шелле — ветка, без шелла — экран поверх.
  Future<void> open(int branch);
}

AppNavigator navOf(BuildContext context) {
  final d = AppNav.maybeOf(context);
  return d == null ? _PlainNavigator(context) : _ShellNavigator(d, sectionsPushOverMenu(context));
}

const List<AppRoute> kBranchRoots = [
  HomeRoute(),
  TutorialRoute(),
  PuzzlesRoute(),
  TournamentRoute(),
  StylesRoute(),
  StatsRoute(),
  RulesRoute(),
  SettingsRoute(),
];

final class _ShellNavigator implements AppNavigator {
  _ShellNavigator(this.d, this.overMenu);

  final AdaptiveRouterDelegate<AppRoute> d;

  /// iOS, телефонная раскладка: раздел — поверх меню ([sectionsPushOverMenu]).
  final bool overMenu;

  @override
  Future<Object?> push(AppRoute route) => d.push(route);

  @override
  Future<void> replace(AppRoute route) => d.replace(route);

  @override
  Future<bool> pop() => d.pop();

  /// На iOS в телефонной раскладке раздел из меню — push с системным
  /// переходом: свайп от левого края возвращает в меню. Иначе — ветка.
  @override
  Future<void> open(int branch) async {
    if (overMenu && branch != AppBranch.play && d.state.activeBranch == AppBranch.play) {
      unawaited(d.push(kBranchRoots[branch], transition: AppTransition.platform));
      return;
    }
    await d.goBranch(branch);
  }
}

final class _PlainNavigator implements AppNavigator {
  _PlainNavigator(this.context);

  final BuildContext context;

  Route<Object?> _route(AppRoute r) =>
      MaterialPageRoute<Object?>(builder: (_) => buildRoutePage(r));

  @override
  Future<Object?> push(AppRoute route) => Navigator.of(context).push<Object?>(_route(route));

  @override
  Future<void> replace(AppRoute route) async {
    await Navigator.of(context).pushReplacement<Object?, Object?>(_route(route));
  }

  @override
  Future<bool> pop() => Navigator.of(context).maybePop();

  @override
  Future<void> open(int branch) => push(kBranchRoots[branch]);
}

/// «Назад» в шапке корня раздела на телефоне: разделы там — ветки без
/// панели, и вернуться можно только в главное меню. В широкой раскладке
/// разделы переключает панель, стрелка не нужна.
///
/// Раздел, открытый поверх меню (iOS, [sectionsPushOverMenu]), — та же
/// стрелка «В меню», только она снимает экран, а не меняет ветку.
Widget? shellLeading(BuildContext context) {
  // iPhone Duo: «В меню» стоит в системной колонке (ScreenToolbar).
  if (ToolbarVertical.of(context)) return null;
  final back = _toMenu(context);
  if (back == null) return null;
  return IconButton(
    icon: const Icon(Icons.arrow_back_rounded),
    tooltip: context.l10n.navBackToMenu,
    onPressed: back,
  );
}

/// Что делает «В меню» на экране [context]; `null` — кнопки нет.
VoidCallback? _toMenu(BuildContext context) {
  final d = AppNav.maybeOf(context);
  if (d == null) return null;
  if (isSectionOverMenu(context, d)) return () => unawaited(d.pop());
  if (Navigator.of(context).canPop() || isWideShell(context)) return null;
  return () => unawaited(d.goBranch(AppBranch.play));
}

/// Шапка экрана, описанная через [PaneToolbar]: на iPhone Duo её кнопки
/// стоят в системной колонке, как просит Apple, — сверху «Назад» или «В
/// меню», — а шапка их не рисует. Везде, где колонки нет, [builder] получает
/// `vertical: false` и рисует шапку ровно как раньше: [shellLeading] на корне
/// раздела и обычную стрелку `AppBar` на вложенном экране.
///
/// На корне раздела в телефонной раскладке кнопка — «В меню»; на вложенном
/// экране пакет сам ставит «Назад» ([PaneToolbar.navigation] пустой); в
/// корне широкой раскладки кнопки нет вовсе — разделы переключает панель.
class ScreenToolbar extends StatelessWidget {
  const ScreenToolbar({super.key, required this.builder});

  /// `vertical` — кнопки в колонке: у `AppBar` не должно быть своей стрелки
  /// (`leading: null`, `automaticallyImplyLeading: false`).
  final Widget Function(BuildContext context, bool vertical) builder;

  @override
  Widget build(BuildContext context) {
    final toMenu = _toMenu(context);
    return PaneToolbar(
      navigation: toMenu != null
          ? PaneToolbarItem(
              icon: Icons.arrow_back_rounded,
              label: context.l10n.navBackToMenu,
              onPressed: toMenu,
            )
          : null,
      builder: (context, toolbar) => builder(context, toolbar.isVertical),
    );
  }
}

/// Кнопки шапки корня раздела стоят в системной колонке iPhone Duo
/// ([ScreenToolbar] вокруг страницы, `app_shell.dart`): тогда [shellLeading]
/// не рисует свою стрелку. Везде, где колонки нет, — `false`.
class ToolbarVertical extends InheritedWidget {
  const ToolbarVertical({super.key, required this.vertical, required super.child});

  final bool vertical;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ToolbarVertical>()?.vertical ?? false;

  @override
  bool updateShouldNotify(ToolbarVertical oldWidget) => oldWidget.vertical != vertical;
}
