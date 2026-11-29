import 'package:chess/app/app.dart';
import 'package:chess/core/remote_config/remote_config.dart';
import 'package:chess/core/storage/kv_store.dart';
import 'package:chess/features/events/seasonal_events.dart';
import 'package:chess/features/progress/progress_provider.dart';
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
}
