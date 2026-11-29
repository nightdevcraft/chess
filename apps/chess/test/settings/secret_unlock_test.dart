import 'package:chess/app/env.dart';
import 'package:chess/core/settings/core_settings.dart';
import 'package:chess/core/storage/kv_store.dart';
import 'package:chess/features/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../golden/harness.dart' show app, setPhone, shell;

void main() {
  // Жест секрета есть только в сборке для RuStore (константа сборки).
  setUp(() => debugSecretUnlockOverride = true);
  tearDown(() => debugSecretUnlockOverride = null);

  Future<Finder> revealVersionRow(WidgetTester tester) async {
    final row = find.byKey(kSettingsVersionRowKey).hitTestable();
    await tester.scrollUntilVisible(row, 300, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(row, findsOneWidget);
    return row;
  }

  testWidgets('10 нажатий по версии переключают секрет', (tester) async {
    await setPhone(tester);
    final kv = MemoryKvStore();
    await tester.pumpWidget(app(const SettingsScreen(), kv: kv));
    await tester.pump(const Duration(milliseconds: 400));

    final row = await revealVersionRow(tester);

    bool unlocked() =>
        ProviderScope.containerOf(tester.element(find.byType(SettingsScreen))).read(coreSettingsProvider).unlockAll;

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
    expect(kv.get<bool>('core.unlockAll'), isTrue);
    expect(find.text('Готово'), findsOneWidget);
    await dismissSnack();

    await taps(10);
    expect(unlocked(), isFalse);
    expect(kv.get<bool>('core.unlockAll'), isFalse);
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

  group('в релизе — по удалённому конфигу', () {
    setUp(() => debugDevToolsOverride = false);
    tearDown(() => debugDevToolsOverride = null);

    Future<bool> tenTaps(WidgetTester tester, MemoryKvStore kv) async {
      await setPhone(tester);
      await tester.pumpWidget(app(const SettingsScreen(), kv: kv));
      await tester.pump(const Duration(milliseconds: 400));
      final row = await revealVersionRow(tester);
      for (var i = 0; i < 10; i++) {
        await tester.tap(row);
        await tester.pump(const Duration(milliseconds: 200));
      }
      final on = ProviderScope.containerOf(
        tester.element(find.byType(SettingsScreen)),
      ).read(coreSettingsProvider).unlockAll;
      await tester.pump(const Duration(seconds: 6));
      return on;
    }

    testWidgets('без secretTaps — 10 нажатий ничего не делают', (tester) async {
      final kv = MemoryKvStore();
      expect(await tenTaps(tester, kv), isFalse);
      expect(kv.get<bool>('core.unlockAll'), isNull);
    });

    testWidgets('secretTaps: true — включают', (tester) async {
      final kv = MemoryKvStore()..put('core.remoteConfig.raw', '{"app": {"secretTaps": true}}');
      expect(await tenTaps(tester, kv), isTrue);
      expect(kv.get<bool>('core.unlockAll'), isTrue);
    });

    testWidgets('secretReset: true — режим выключается на старте', (tester) async {
      final kv = MemoryKvStore()
        ..put('core.unlockAll', true)
        ..put('core.remoteConfig.raw', '{"app": {"secretReset": true}}');
      await setPhone(tester);
      await tester.pumpWidget(shell(kv: kv));
      await tester.pump(const Duration(milliseconds: 500));
      expect(kv.get<bool>('core.unlockAll'), isFalse);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 6));
    });
  });
}
