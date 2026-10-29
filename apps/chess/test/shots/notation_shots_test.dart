@Tags(['golden'])
library;

import 'package:chess/features/settings/rules_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../golden/harness.dart';

/// Запись ходов по-русски: список ходов партии и таблица в словаре.
void main() {
  setUpAll(loadFonts);

  testWidgets('notation_glossary', (tester) async {
    await setPhone(tester);
    await tester.pumpWidget(app(const RulesScreen()));
    await tester.pump();
    await tester.tap(find.byType(Tab).at(1));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/notation_glossary.png'));
  });
}
