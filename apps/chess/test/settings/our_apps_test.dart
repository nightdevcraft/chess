import 'package:chess/features/settings/our_apps.dart';
import 'package:chess/features/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../golden/harness.dart' show app, setPhone;

void main() {
  test('Шумок и Нарды, иконки на месте', () {
    expect(kOurApps.map((a) => a.package), ['ru.nightdevcraft.shumok', 'ru.nightdevcraft.nardy']);
  });

  const targetPlatforms = TargetPlatformVariant({TargetPlatform.iOS, TargetPlatform.macOS});
  const android = TargetPlatformVariant({TargetPlatform.android});
  const links = MethodChannel('chess/links');
  final list = find.byType(Scrollable);
  final section = find.text('НАШИ ПРИЛОЖЕНИЯ');
  final shumok = find.text('Шумок');
  final nardy = find.text('Нарды');

  Future<void> openSettings(WidgetTester tester) async {
    await setPhone(tester);
    await tester.pumpWidget(app(const SettingsScreen()));
    await tester.pumpAndSettle();
  }

  testWidgets('Android: установленные приложения запускаются, остальные открываются в магазине', (tester) async {
    final launches = <Object?>[];
    final urls = <Object?>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(links, (call) async {
      switch (call.method) {
        case 'isInstalled':
          return call.arguments == kShumokPackage;
        case 'launch':
          launches.add(call.arguments);
          return true;
        case 'installerPackage':
          return 'com.android.vending';
        case 'openUrl':
          urls.add(call.arguments);
          return true;
        default:
          throw MissingPluginException(call.method);
      }
    });
    addTearDown(() => messenger.setMockMethodCallHandler(links, null));

    await openSettings(tester);
    await tester.scrollUntilVisible(section.hitTestable(), 250, scrollable: list);
    await tester.pumpAndSettle();
    expect(section.hitTestable(), findsOneWidget);
    for (final title in [shumok, nardy]) {
      await tester.scrollUntilVisible(title.hitTestable(), 150, scrollable: list);
      await tester.pumpAndSettle();
      await tester.tap(title.hitTestable());
      await tester.pumpAndSettle();
    }
    expect(launches, [kShumokPackage]);
    expect(urls, ['market://details?id=$kNardyPackage']);
  }, variant: android);

  testWidgets('Apple: раздела нет во всём списке настроек', (tester) async {
    await openSettings(tester);
    final position = tester.state<ScrollableState>(list).position;
    while (true) {
      expect(section, findsNothing);
      expect(shumok, findsNothing);
      expect(nardy, findsNothing);
      final remaining = position.maxScrollExtent - position.pixels;
      if (remaining <= 0) break;
      position.jumpTo(position.pixels + (remaining < 300 ? remaining : 300));
      await tester.pumpAndSettle();
    }
  }, variant: targetPlatforms);
}
