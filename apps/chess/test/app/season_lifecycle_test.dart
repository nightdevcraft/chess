import 'dart:async';

import 'package:chess/app/app.dart';
import 'package:chess/app/theme.dart';
import 'package:chess/app/widgets.dart';
import 'package:chess/core/analytics/analytics.dart';
import 'package:chess/core/remote_config/remote_config.dart';
import 'package:chess/core/storage/kv_store.dart';
import 'package:chess/features/board/board_theme.dart';
import 'package:chess/features/events/event_card.dart';
import 'package:chess/features/events/seasonal_events.dart';
import 'package:chess/features/progress/progress_provider.dart';
import 'package:chess/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../golden/harness.dart';

void main() {
  testWidgets('локальная полночь переключает ивент, resume загружает новые настройки', (tester) async {
    await setPhone(tester);
    final originalClock = eventClock;
    addTearDown(() => eventClock = originalClock);
    var now = DateTime(2027, 1, 10, 23, 59, 59);
    eventClock = () => now;
    final kv = MemoryKvStore();
    const cached = '{"app":{"events":{"newyear":{"from":"2026-12-20","to":"2027-01-10"}}}}';
    await kv.put('core.remoteConfig.raw', cached);
    var body = '{"app":{"events":{"halloween":{"from":"2027-01-11","to":"2027-01-11"}}}}';
    var fetches = 0;
    final loader = RemoteConfigLoader(
      url: 'https://example.com/config.json',
      kv: kv,
      fetch: (_, _) async {
        fetches++;
        return body;
      },
    );

    await tester.pumpWidget(shell(kv: kv, overrides: [remoteConfigLoaderProvider.overrideWithValue(loader)]));
    final context = tester.element(find.byType(ChessApp));
    final container = ProviderScope.containerOf(context, listen: false);
    String? season() => container.read(activeSeasonProvider)?.key;
    expect(season(), 'newyear-2026');

    now = DateTime(2027, 1, 11);
    await tester.pump(const Duration(seconds: 1));
    expect(season(), isNull);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(fetches, 1);
    expect(season(), 'halloween-2027');

    body = 'invalid JSON';
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(fetches, 2);
    expect(season(), 'halloween-2027');
    expect(activeSeason(now, loader.cached().app)?.key, 'halloween-2027');

    await tester.pumpWidget(const SizedBox());
  });

  for (final lang in ['ru', 'en']) {
    testWidgets('открытое зимнее окно обновляется с сервера ($lang)', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.binding.platformDispatcher.textScaleFactorTestValue = 1.4;
      addTearDown(tester.view.reset);
      addTearDown(tester.binding.platformDispatcher.clearTextScaleFactorTestValue);
      final originalClock = eventClock;
      addTearDown(() => eventClock = originalClock);
      eventClock = () => DateTime(2026, 12, 28, 12);
      final kv = MemoryKvStore();
      var response = Completer<String>();
      final loader = RemoteConfigLoader(
        url: 'https://example.com/config.json',
        kv: kv,
        fetch: (_, _) => response.future,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            analyticsProvider.overrideWithValue(const NoAnalytics()),
            kvStoreProvider.overrideWithValue(kv),
            themesProvider.overrideWithValue(loadThemes()),
            remoteConfigLoaderProvider.overrideWithValue(loader),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: Locale(lang),
            theme: buildAppTheme(BoardTheme.night, large: false),
            builder: (context, child) => BoardThemeScope(theme: BoardTheme.night, child: child!),
            home: const Scaffold(
              body: Align(alignment: Alignment.topCenter, child: EventCard()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final card = find.byType(EventCard);
      final dialog = find.byType(AlertDialog);
      final winterPreview = find.byWidgetPredicate((widget) => widget is ThemeSwatch && widget.theme.id == 'winter');
      expect(find.descendant(of: card, matching: winterPreview), findsOneWidget);
      final container = ProviderScope.containerOf(tester.element(card), listen: false);
      await tester.tap(card);
      await tester.pumpAndSettle();
      expect(find.descendant(of: dialog, matching: winterPreview), findsWidgets);
      expect(find.text(lang == 'ru' ? 'Доска «Новогодняя»' : 'Board «New Year»'), findsOneWidget);
      expect(tester.takeException(), isNull);

      Future<void> update(String body) async {
        final request = container.read(remoteConfigProvider.notifier).refresh();
        response.complete(body);
        await request;
        response = Completer<String>();
        await tester.pumpAndSettle();
      }

      await update(
        '{"app":{"events":{"newyear":{"off":true},'
        '"halloween":{"from":"2026-12-27","to":"2026-12-29"}}}}',
      );
      expect(find.descendant(of: dialog, matching: winterPreview), findsNothing);
      expect(find.descendant(of: dialog, matching: find.text(lang == 'ru' ? 'Хэллоуин' : 'Halloween')), findsOneWidget);
      await update('{"app":{"events":{"newyear":{"off":true}}}}');
      expect(find.text(EventTexts.unavailable.get(lang)), findsOneWidget);
      await tester.tap(find.text(EventTexts.gotIt.get(lang)));
      await tester.pumpAndSettle();
      expect(dialog, findsNothing);
      expect(find.descendant(of: card, matching: winterPreview), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
