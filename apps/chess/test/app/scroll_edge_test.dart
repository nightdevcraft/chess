import 'package:chess/app/nav/app_route.dart';
import 'package:chess/app/nav/app_nav.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../golden/harness.dart';

void main() {
  testWidgets('Прокрутка меню и разделов доходит до нижнего края iPhone', (tester) async {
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
      expect(tester.takeException(), isNull);
    }
  });
}
