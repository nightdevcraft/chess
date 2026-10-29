import 'package:chess/app/theme.dart';
import 'package:chess/app/widgets.dart';
import 'package:chess/features/board/board_layout.dart';
import 'package:chess/features/board/board_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _board = Key('board');
const _card = Key('card');

const _short = 'Ход белых.';
final _long = List.filled(40, 'Длинное объяснение шага урока, которое не влезает в карточку.').join(' ');

Future<void> _pump(WidgetTester tester, String text, {Size size = const Size(390, 800)}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  const t = BoardTheme.night;
  await tester.pumpWidget(BoardThemeScope(
    theme: t,
    child: MaterialApp(
      theme: buildAppTheme(t, large: false),
      home: Scaffold(
        body: BoardWithPanel(
          board: (_) => const ColoredBox(key: _board, color: Colors.brown),
          info: (_) => Panel(key: _card, child: Text(text)),
          actions: FilledButton(onPressed: () {}, child: const Text('Далее')),
        ),
      ),
    ),
  ));
  await tester.pump();
  // Полоса прокрутки проявляется за пару кадров.
  await tester.pump(const Duration(milliseconds: 300));
}

ScrollPosition _infoScroll(WidgetTester tester) => tester
    .state<ScrollableState>(find.descendant(of: find.byType(Scrollbar), matching: find.byType(Scrollable)))
    .position;

void main() {
  testWidgets('телефон: высота доски не зависит от длины текста', (tester) async {
    await _pump(tester, _short);
    final short = tester.getSize(find.byKey(_board));
    await _pump(tester, _long);
    final long = tester.getSize(find.byKey(_board));
    expect(short.height, greaterThan(300));
    expect(long, short);
  });

  testWidgets('телефон: короткий текст — карточка во всю область, без прокрутки', (tester) async {
    await _pump(tester, _short);
    final area = tester.getRect(find.byType(Scrollbar));
    final card = tester.getRect(find.byKey(_card));
    expect(card.height, moreOrLessEquals(area.height, epsilon: 0.5));
    expect(card.bottom, lessThanOrEqualTo(area.bottom + 0.5));
    expect(_infoScroll(tester).maxScrollExtent, 0);
    expect(find.byType(Scrollbar), isNot(paints..something((m, _) => m == #drawLine)));
  });

  testWidgets('телефон: длинный текст прокручивается, полоса прокрутки видна', (tester) async {
    await _pump(tester, _long);
    final bar = tester.widget<Scrollbar>(find.byType(Scrollbar));
    expect(bar.thumbVisibility, isTrue);
    // Ползунок нарисован сразу, без касания: дорожка, затем непрозрачный
    // ползунок у правого края.
    expect(
      find.byType(Scrollbar),
      paints
        ..line()
        ..something((m, a) => m == #drawRect && (a[1] as Paint).color.a > 0.5),
    );
    final pos = _infoScroll(tester);
    expect(pos.maxScrollExtent, greaterThan(0));
    expect(pos.pixels, 0);
    await tester.dragFrom(tester.getCenter(find.byType(Scrollbar)), const Offset(0, -200));
    await tester.pump();
    expect(pos.pixels, greaterThan(0));
    // Кнопка остаётся на месте — прокручивается только текст.
    expect(tester.getRect(find.byType(FilledButton)).bottom, lessThanOrEqualTo(800));
  });

  testWidgets('широко: длинный текст в колонке тоже прокручивается', (tester) async {
    await _pump(tester, _long, size: const Size(1180, 820));
    expect(find.byType(Scrollbar), findsOneWidget);
    expect(_infoScroll(tester).maxScrollExtent, greaterThan(0));
  });
}
