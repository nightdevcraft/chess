import 'package:chess/features/game/side_draw.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../golden/harness.dart';

void main() {
  for (final (whiteLeft, expected) in [(true, Side.white), (false, Side.black)]) {
    testWidgets('левая карточка, белая ${whiteLeft ? 'слева' : 'справа'} → ${expected.name}', (tester) async {
      Side? got;
      await tester.pumpWidget(app(Scaffold(body: SideDraw(whiteLeft: whiteLeft, onDone: (s) => got = s))));
      await tester.pump();
      expect(find.byType(FilledButton), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('hand0')));
      await tester.pumpAndSettle();
      // Вторая карточка уже не открывается.
      await tester.tap(find.byKey(const ValueKey('hand1')), warnIfMissed: false);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FilledButton));
      expect(got, expected);
    });
  }
}
