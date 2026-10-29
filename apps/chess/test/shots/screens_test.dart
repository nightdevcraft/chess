@Tags(['golden'])
library;

import 'package:chess/features/game/game_screen.dart';
import 'package:chess/features/game/match_controller.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../golden/harness.dart';

/// Снимки экрана партии для глаз: `flutter test --update-goldens test/shots`.
void main() {
  setUpAll(loadFonts);

  Future<MatchController> game(WidgetTester tester) async {
    final c = MatchController.fromPosition(fen: midgameFen(), level: BotLevel.amateur, wait: (_) async {});
    await tester.runAsync(c.start);
    c.tapSquare(Square.fromName('f3'));
    return c;
  }

  for (final (name, size, theme) in [
    ('phone_night', const Size(390, 844), 'night'),
    ('phone_walnut', const Size(390, 844), 'walnut'),
    ('tablet_tiles', const Size(1180, 820), 'tiles'),
    ('phone_marble_black', const Size(390, 844), 'marble'),
  ]) {
    testWidgets(name, (tester) async {
      tester.view.physicalSize = size * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final c = await game(tester);
      await tester.pumpWidget(app(GameScreen(start: const NewMatch(BotLevel.amateur), debugController: c), theme: theme));
      await tester.pump(const Duration(seconds: 1));
      await expectLater(find.byType(GameScreen), matchesGoldenFile('out/$name.png'));
    });
  }
}
