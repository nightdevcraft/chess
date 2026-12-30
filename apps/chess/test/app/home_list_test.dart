import 'package:chess/features/menu/home_list.dart';
import 'package:chess/features/menu/menu_screen.dart';
import 'package:chess/features/menu/play_home.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../golden/harness.dart' show app, loadFonts;

void main() {
  setUpAll(loadFonts);

  for (final size in [const Size(375, 600), const Size(760, 550), const Size(1024, 650)]) {
    testWidgets('Награда доступна без прокрутки при $size', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
      final phone = size.width < 600;
      await tester.pumpWidget(app(phone ? const MenuScreen() : const PlayHome()));
      await tester.pump(const Duration(milliseconds: 400));
      final reward = phone ? find.textContaining('Награда дня') : find.text('Забрать');
      expect(reward.hitTestable(), findsOneWidget);
      await tester.tap(reward);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
    });
  }

  testWidgets('Фейд только при наличии контента ниже экрана', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 600);
    addTearDown(tester.view.reset);
    final boundary = GlobalKey();
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: RepaintBoundary(
        key: boundary,
        child: const HomeList(
          padding: EdgeInsets.zero,
          children: [ColoredBox(color: Colors.white, child: SizedBox(height: 900))],
        ),
      ),
    ));

    Future<int> bottomAlpha() async {
      await tester.pumpAndSettle();
      final box = boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      return (await tester.runAsync(() async {
        final image = await box.toImage();
        final bytes = (await image.toByteData())!;
        image.dispose();
        return bytes.getUint8(bytes.lengthInBytes - 1);
      }))!;
    }

    expect(await bottomAlpha(), lessThan(20));
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    expect(await bottomAlpha(), 255);
    await tester.drag(find.byType(ListView), const Offset(0, 250));
    expect(await bottomAlpha(), lessThan(20));
    tester.view.physicalSize = const Size(800, 900);
    expect(await bottomAlpha(), 255);
  });
}
