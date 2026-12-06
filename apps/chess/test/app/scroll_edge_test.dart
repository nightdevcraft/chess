import 'package:chess/app/nav/app_route.dart';
import 'package:chess/features/progress/stats_screen.dart';
import 'package:chess/features/tutorial/tutorial_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../golden/harness.dart';

void main() {
  testWidgets('Прокрутка меню и разделов доходит до нижнего края iPhone', (
    tester,
  ) async {
    await setPhone(tester);
    tester.view.padding = const FakeViewPadding(top: 118, bottom: 68);
    await tester.pumpWidget(shell());
    await tester.pumpAndSettle();
    final nav = delegateOf(tester);
    for (final branch in [
      AppBranch.play,
      AppBranch.tutorial,
      AppBranch.puzzles,
      AppBranch.tournament,
      AppBranch.styles,
      AppBranch.stats,
      AppBranch.settings,
    ]) {
      nav.goBranch(branch);
      await tester.pumpAndSettle();
      final scrolls = find.byType(Scrollable).hitTestable();
      expect(scrolls, findsWidgets, reason: 'branch $branch');
      final bottom = tester.getBottomRight(scrolls.first).dy;
      expect(bottom, closeTo(phone.height, 1), reason: 'branch $branch');
      if (branch == AppBranch.stats || branch == AppBranch.tutorial) {
        final list = find.ancestor(
          of: scrolls.first,
          matching: find.byType(ListView),
        );
        final padding =
            tester.widget<ListView>(list.first).padding! as EdgeInsets;
        expect(padding.bottom, 58, reason: 'branch $branch');
      }
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('Широкие списки с рекламным слотом сохраняют нижнее поле', (
    tester,
  ) async {
    await setPhone(tester);
    tester.view.physicalSize = const Size(2048, 1536);
    tester.view.padding = const FakeViewPadding(bottom: 68);
    for (final (screen, scrollType) in [
      (const StatsScreen(), SingleChildScrollView),
      (const TutorialScreen(), ListView),
    ]) {
      await tester.pumpWidget(app(screen));
      await tester.pumpAndSettle();
      final list = find.byType(scrollType).hitTestable().first;
      final widget = tester.widget(list);
      final padding = switch (widget) {
        SingleChildScrollView(:final padding) => padding,
        BoxScrollView(:final padding) => padding,
        _ => null,
      };
      expect((padding! as EdgeInsets).bottom, 58, reason: '$screen');
      expect(tester.getBottomRight(list).dy, 768, reason: '$screen');
    }
  });

  testWidgets('Коллекция сохраняет нижнее поле во всех видах вкладок', (
    tester,
  ) async {
    await setPhone(tester);
    tester.view.padding = const FakeViewPadding(bottom: 68);
    await tester.pumpWidget(shell());
    await tester.pumpAndSettle();
    delegateOf(tester).goBranch(AppBranch.styles);
    await tester.pumpAndSettle();
    final tabs = DefaultTabController.of(tester.element(find.byType(TabBar)));

    for (final (index, scrollType) in [
      (0, ListView),
      (1, GridView),
      (5, CustomScrollView),
    ]) {
      tabs.index = index;
      await tester.pumpAndSettle();
      final list = find.byType(scrollType).hitTestable().first;
      expect(tester.getBottomRight(list).dy, phone.height);
      final widget = tester.widget<ScrollView>(list);
      final padding = widget is CustomScrollView
          ? widget.slivers.whereType<SliverPadding>().last.padding
          : (widget as BoxScrollView).padding;
      expect((padding! as EdgeInsets).bottom, 58, reason: 'tab $index');
    }
  });
}
