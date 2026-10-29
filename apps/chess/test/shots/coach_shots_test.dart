@Tags(['golden'])
library;

import 'package:chess/features/tutorial/tutorial_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../golden/harness.dart';

/// Подсказка пальцем в обучении: урок «Слон», задание; игрок не трогает
/// доску — через 6 с палец стучит по слону, ещё через 8 с показывает ход.
/// Картинки для глаз (`out/coach_*.png`).
void main() {
  setUpAll(loadFonts);

  testWidgets('coach', (tester) async {
    await setPhone(tester);
    await tester.pumpWidget(app(const LessonScreen(index: 2)));
    await tester.pump();
    await tester.tap(find.byType(FilledButton).last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(seconds: 6));
    await tester.pump(const Duration(milliseconds: 500));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/coach_tap.png'));
    await tester.pump(const Duration(milliseconds: 600));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/coach_tap2.png'));
    await tester.pump(const Duration(seconds: 8));
    await tester.pump(const Duration(milliseconds: 1100));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/coach_demo.png'));
    await tester.pumpWidget(const SizedBox());
  });
}
