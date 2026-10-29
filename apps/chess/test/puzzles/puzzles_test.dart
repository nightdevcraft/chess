import 'dart:convert';
import 'dart:io';

import 'package:chess/features/board/board_view.dart';
import 'package:chess/features/puzzles/puzzles_screen.dart';
import 'package:chess_engine/chess_engine.dart' hide File;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../golden/harness.dart';

List<Object?> _raw() =>
    (jsonDecode(File('assets/content/puzzles.json').readAsStringSync()) as Map)['puzzles']! as List<Object?>;

void main() {
  test('база задач: все задачи читаются и проигрываются, id не повторяются', () {
    final raw = _raw();
    final list = [for (final j in raw) Puzzle.fromJson(j)];
    expect(list.whereType<Puzzle>(), hasLength(raw.length), reason: 'есть битые задачи');
    expect(list.map((p) => p!.id).toSet(), hasLength(list.length));
    expect(list.map((p) => p!.fen).toSet(), hasLength(list.length));
    for (final t in ['mate1', 'mate2', 'mate3', 'material']) {
      expect(list.where((p) => p!.theme == t), isNotEmpty, reason: t);
    }
  });

  test('битая задача отбрасывается', () {
    expect(Puzzle.fromJson({'id': 'x', 'fen': kInitialFEN, 'line': ['e2e5']}), isNull);
    expect(Puzzle.fromJson({'id': 'x', 'fen': kInitialFEN, 'line': ['e2e4'], 'theme': 'mate1'}), isNull);
    expect(Puzzle.fromJson({'id': 'x', 'fen': 'мусор', 'line': ['e2e4']}), isNull);
  });

  Future<void> play(WidgetTester tester, String uci) async {
    final m = NormalMove.fromUci(uci);
    tester.widget<BoardView>(find.byType(BoardView)).onTapSquare!(m.from);
    await tester.pump();
    tester.widget<BoardView>(find.byType(BoardView)).onTapSquare!(m.to);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 2));
  }

  testWidgets('мат в 2: ход, ответ соперника, мат — «Верно!»', (tester) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final p = [for (final j in _raw()) Puzzle.fromJson(j)!].firstWhere((p) => p.theme == 'mate2');
    await tester.pumpWidget(app(Scaffold(body: PuzzleScreen(puzzles: [p], index: 0))));
    await tester.pump();
    await tester.runAsync(() async {
      await play(tester, p.line[0]);
    });
    await tester.pump(const Duration(seconds: 2));
    await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 2)));
    await tester.pump(const Duration(seconds: 2));
    await play(tester, p.line[2]);
    expect(find.text('Верно! Задача решена.'), findsOneWidget);
  });

  testWidgets('неверный ход — стрелка с ответом и «Ещё раз»', (tester) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final p = [for (final j in _raw()) Puzzle.fromJson(j)!].firstWhere((p) => p.theme == 'material');
    final g = ChessGame.fromFen(p.fen);
    final wrong = g.allMoves().firstWhere((m) => m.uci != p.line.first);
    await tester.pumpWidget(app(Scaffold(body: PuzzleScreen(puzzles: [p], index: 0))));
    await tester.pump();
    await play(tester, wrong.uci);
    expect(find.text('Есть ход сильнее — он показан стрелкой.'), findsOneWidget);
    final board = tester.widget<BoardView>(find.byType(BoardView));
    expect(board.scene.hint, (NormalMove.fromUci(p.line.first).from, NormalMove.fromUci(p.line.first).to));
    expect(find.text('Ещё раз'), findsOneWidget);
  });
}
