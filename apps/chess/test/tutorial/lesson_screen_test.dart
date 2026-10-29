import 'package:chess/features/board/board_view.dart';
import 'package:chess/features/game/match_controller.dart';
import 'package:chess/features/tutorial/tutorial_screen.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../golden/harness.dart';

void main() {
  testWidgets('урок «Ладья»: неверный ход — «Заново», верный — «Верно!»', (tester) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(const LessonScreen(index: 1)));
    await tester.pump();
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.text('Далее'));
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.text('Возьмите ладьёй чёрного коня.'), findsOneWidget);

    Future<void> move(String from, String to) async {
      final board = tester.widget<BoardView>(find.byType(BoardView));
      board.onTapSquare!(Square.fromName(from));
      await tester.pump();
      tester.widget<BoardView>(find.byType(BoardView)).onTapSquare!(Square.fromName(to));
      await tester.pump(const Duration(seconds: 1));
    }

    await move('d2', 'd3');
    expect(find.text('Не совсем. Попробуйте ещё раз.'), findsOneWidget);
    await tester.tap(find.text('Заново'));
    await tester.pump(const Duration(milliseconds: 300));
    await move('d2', 'd5');
    expect(find.text('Верно!'), findsOneWidget);
    expect(find.text('Далее'), findsOneWidget);
  });

  test('контроллер урока: ход отдаётся наружу, бот не отвечает', () async {
    final played = <String>[];
    final c = MatchController.fromPosition(
      fen: '4k3/8/8/3n4/8/8/3R4/4K3 w - - 0 1',
      level: BotLevel.novice,
      wait: (_) async {},
      onHumanPlay: (m) => played.add(m.uci),
    );
    await c.start();
    c.tapSquare(Square.fromName('d2'));
    c.tapSquare(Square.fromName('d5'));
    await Future<void>.delayed(Duration.zero);
    expect(played, ['d2d5']);
    expect(c.game.ply, 1, reason: 'бот не ответил');
    c.dispose();
  });
}
