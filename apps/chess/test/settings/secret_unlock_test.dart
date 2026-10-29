import 'package:chess/core/settings/core_settings.dart';
import 'package:chess/features/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../golden/harness.dart' show app, setPhone;

void main() {
  testWidgets('10 нажатий по версии переключают секрет', (tester) async {
    await setPhone(tester);
    await tester.pumpWidget(app(const SettingsScreen()));
    await tester.pump(const Duration(milliseconds: 400));

    final row = find.byKey(kSettingsVersionRowKey);
    await tester.scrollUntilVisible(row, 300, scrollable: find.byType(Scrollable).first);
    await tester.pump();

    bool unlocked() => ProviderScope.containerOf(tester.element(find.byType(SettingsScreen)))
        .read(coreSettingsProvider)
        .unlockAll;

    Future<void> taps(int n) async {
      for (var i = 0; i < n; i++) {
        await tester.tap(row);
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    // Снекбар мог бы закрыть строку — дожидаемся, пока он уйдёт.
    Future<void> dismissSnack() async {
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 1));
    }

    expect(unlocked(), isFalse);

    await taps(10);
    expect(unlocked(), isTrue);
    expect(find.text('Готово'), findsOneWidget);
    await dismissSnack();

    await taps(10);
    expect(unlocked(), isFalse);
    // Прежний снекбар сначала уезжает, новый — выезжает.
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('Отменено'), findsOneWidget);
    await dismissSnack();

    // Пауза больше 2 секунд сбрасывает счёт.
    await taps(5);
    await tester.pump(const Duration(seconds: 3));
    await taps(5);
    expect(unlocked(), isFalse);

    // Досматриваем: таймер сброса и снекбары не должны остаться висеть.
    await tester.pump(const Duration(seconds: 5));
  });
}
