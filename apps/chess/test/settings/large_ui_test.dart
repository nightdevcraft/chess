import 'dart:convert';
import 'dart:io';

import 'package:chess/app/app.dart';
import 'package:chess/app/theme.dart';
import 'package:chess/core/config/app_config.dart';
import 'package:chess/core/feedback/feedback.dart';
import 'package:chess/core/storage/kv_store.dart';
import 'package:chess/features/board/board_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

BoardTheme _theme(String id, {bool? largeUi}) {
  final j = jsonDecode(File('assets/themes/$id.json').readAsStringSync()) as Map<String, Object?>;
  if (largeUi != null) j['largeUi'] = largeUi;
  return BoardTheme.fromJson(j);
}

/// Приложение целиком: размер интерфейса задаётся в `ChessApp`.
Future<void> _pump(WidgetTester tester, {required bool large, required BoardTheme theme}) async {
  tester.view.physicalSize = const Size(390, 844) * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final kv = MemoryKvStore()
    ..put('core.locale', 'ru')
    ..put('core.largeUi', large);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      appConfigProvider.overrideWithValue(const AppConfig(
        appName: 'Нарды',
        packageName: 'ru.nightdevcraft.nardy',
        version: '0.2.0',
        channelPrefix: 'nardy',
        privacyPolicyUrl: 'https://example.com',
      )),
      kvStoreProvider.overrideWithValue(kv),
      themesProvider.overrideWithValue({'night': BoardTheme.night}),
      soundPlayerProvider.overrideWithValue(const NoSound()),
      currentThemeProvider.overrideWithValue(theme),
    ],
    child: const ChessApp(),
  ));
  await tester.pump(const Duration(milliseconds: 400));
}

/// Масштаб текста там, где живут экраны, и высота кнопки «Играть» в меню.
(double, double) _measure(WidgetTester tester) {
  final context = tester.element(find.byType(Scaffold).first);
  final button = tester.getSize(find.widgetWithText(FilledButton, 'Играть'));
  return (MediaQuery.textScalerOf(context).scale(10) / 10, button.height);
}

void main() {
  testWidgets('обычный интерфейс: текст ×1, кнопка 50', (tester) async {
    await _pump(tester, large: false, theme: BoardTheme.night);
    final (scale, button) = _measure(tester);
    expect(scale, moreOrLessEquals(1));
    expect(button, 50);
  });

  testWidgets('крупный интерфейс: текст ×1.15, кнопка 58', (tester) async {
    await _pump(tester, large: true, theme: BoardTheme.night);
    final (scale, button) = _measure(tester);
    expect(scale, moreOrLessEquals(1.15));
    expect(button, 58);
  });

  testWidgets('«Сукно» (бывший «Дворик») больше не включает крупный интерфейс', (tester) async {
    expect(_theme('courtyard').largeUi, isFalse);
    // Даже удалённая тема со старым флагом размер не меняет.
    await _pump(tester, large: false, theme: _theme('courtyard', largeUi: true));
    final (scale, button) = _measure(tester);
    expect(scale, moreOrLessEquals(1));
    expect(button, 50);
  });

  testWidgets('«Сукно» с крупным интерфейсом — как любая тема', (tester) async {
    await _pump(tester, large: true, theme: _theme('courtyard', largeUi: true));
    final (scale, button) = _measure(tester);
    expect(scale, moreOrLessEquals(1.15));
    expect(button, 58);
  });
}
