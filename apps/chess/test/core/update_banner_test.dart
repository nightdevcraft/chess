import 'package:chess/core/remote_config/app_update.dart';
import 'package:chess/core/storage/kv_store.dart';
import 'package:chess/features/menu/menu_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../golden/harness.dart' show app, setPhone;

/// Конфиг из кэша: в нём сборка новее тестовой (0.2.0+1).
MemoryKvStore _cached(String update) =>
    MemoryKvStore()..put('core.remoteConfig.raw', '{"schema": 1, "update": $update}');

void main() {
  testWidgets('меню: плашка обновления, крестик скрывает до следующей сборки', (tester) async {
    await setPhone(tester);
    final kv = _cached('{"android": {"latest_version": "9.9.9", "latest_build": 99, '
        '"notes": {"ru": "Новые задачи и исправления"}}}');
    await tester.pumpWidget(app(const MenuScreen(), kv: kv));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Новые задачи и исправления'), findsOneWidget);
    expect(find.text('Обновить'), findsOneWidget);
    await tester.tap(find.byTooltip('Скрыть'));
    await tester.pump();
    expect(find.text('Обновить'), findsNothing);
    expect(kv.get<int>(UpdateBannerNotifier.dismissedKey), 99);
  });

  testWidgets('без notes — «Доступна версия X»', (tester) async {
    await setPhone(tester);
    await tester.pumpWidget(app(const MenuScreen(), kv: _cached('{"android": {"latest_version": "1.2.0", "latest_build": 5}}')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Доступна версия 1.2.0'), findsOneWidget);
  });

  testWidgets('ниже min_build — «устарела», без крестика', (tester) async {
    await setPhone(tester);
    await tester.pumpWidget(app(const MenuScreen(), kv: _cached('{"android": {"latest_build": 5, "min_build": 3}}')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Эта версия устарела, обновите приложение'), findsOneWidget);
    expect(find.byTooltip('Скрыть'), findsNothing);
  });

  testWidgets('та же сборка — плашки нет', (tester) async {
    await setPhone(tester);
    await tester.pumpWidget(app(const MenuScreen(), kv: _cached('{"android": {"latest_build": 1}}')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Обновить'), findsNothing);
  });

  testWidgets('macOS — плашки нет', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    try {
      await setPhone(tester);
      await tester.pumpWidget(app(const MenuScreen(), kv: _cached('{"android": {"latest_build": 99}, "ios": {"latest_build": 99}}')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Обновить'), findsNothing);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('iOS без ссылки и Apple ID — плашки нет', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await setPhone(tester);
      await tester.pumpWidget(app(const MenuScreen(), kv: _cached('{"ios": {"latest_build": 99}}')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Обновить'), findsNothing);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
