@Tags(['golden'])
library;

import 'package:chess/app/env.dart';
import 'package:chess/core/config/app_config.dart';
import 'package:chess/features/board/board_painter.dart';
import 'package:chess/features/content/tips.dart';
import 'package:chess/features/events/seasonal_events.dart';
import 'package:chess/features/game/game_screen.dart';
import 'package:chess/features/game/match_controller.dart';
import 'package:chess/features/settings/settings_screen.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

/// Минимальный размер содержимого окна Mac — тот же, что `contentMinSize` в
/// `macos/Runner/MainFlutterWindow.swift`. Переполнений нет и ниже (до 480),
/// но при 560 партия с подписями игроков и кнопками ещё видна целиком, без
/// прокрутки; так же, как в Нардах.
const kMacMinWindow = Size(390, 560);

/// Окно Mac в логических точках, без системных отступов.
void macWindow(WidgetTester tester, Size size) {
  // Эталонам хватает 1.5: раскладка — в логических точках.
  const dpr = 1.5;
  tester.view.physicalSize = size * dpr;
  tester.view.devicePixelRatio = dpr;
  addTearDown(tester.view.reset);
}

/// Сборка для Mac: бесплатна, без рекламы, метрики и ссылок на App Store,
/// пока их нет.
final AppConfig macConfig = AppConfig(
  appName: 'Шахматы',
  packageName: 'ru.nightdevcraft.chess',
  version: '1.0.0',
  channelPrefix: 'chess',
  privacyPolicyUrl: 'https://example.com',
  supportEmail: 'nightdevcraft@yandex.ru',
  distribution: Distribution.resolve(flag: 'default', platform: TargetPlatform.macOS, packageName: 'ru.nightdevcraft.chess'),
);

void main() {
  setUpAll(() async {
    tipClock = () => DateTime(2026, 10, 4);
    eventClock = () => DateTime(2026, 10, 4);
    debugBoardClock = () => DateTime(2026, 10, 4);
    debugDevToolsOverride = false;
    await loadFonts();
  });
  tearDownAll(() {
    tipClock = DateTime.now;
    eventClock = DateTime.now;
    debugBoardClock = DateTime.now;
    debugDevToolsOverride = null;
  });

  final mac = TargetPlatformVariant.only(TargetPlatform.macOS);

  for (final (id, size) in [('mac_min', kMacMinWindow), ('mac_1280x800', const Size(1280, 800))]) {
    Future<void> shot(String screen) =>
        expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/apple/${id}_$screen.png'));

    testWidgets('$id: главный экран', (tester) async {
      macWindow(tester, size);
      await tester.pumpWidget(shell(config: macConfig));
      await tester.pump(const Duration(milliseconds: 600));
      await shot('menu');
    }, variant: mac);

    testWidgets('$id: партия', (tester) async {
      macWindow(tester, size);
      // ИИ — мгновенная заглушка (quickBot), Stockfish не запускается.
      final c = MatchController.fromPosition(fen: midgameFen(), level: BotLevel.amateur, wait: (_) async {});
      await tester.runAsync(c.start);
      c.tapSquare(Square.fromName('f3'));
      await tester.pumpWidget(
        app(GameScreen(start: const NewMatch(BotLevel.amateur), debugController: c), config: macConfig),
      );
      await tester.pump(const Duration(seconds: 1));
      await shot('game');
    }, variant: mac);

    testWidgets('$id: настройки без статистики, вибрации, «Оценить» и Нард', (tester) async {
      macWindow(tester, size);
      await tester.pumpWidget(app(const SettingsScreen(), config: macConfig));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Анонимная статистика'), findsNothing);
      expect(find.text('Вибрация'), findsNothing);
      expect(find.textContaining('Оценить'), findsNothing);
      expect(find.text('Нарды'), findsNothing);
      await shot('settings');
    }, variant: mac);
  }
}
