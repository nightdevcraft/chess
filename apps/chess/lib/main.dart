import 'dart:async';
import 'dart:ui' as ui;

import 'package:adaptive_nav_ios/adaptive_nav_ios.dart';
import 'package:chess/app/app.dart';
import 'package:chess/app/env.dart';
import 'package:chess/app/orientation_policy.dart';
import 'package:chess/app/splash.dart';
import 'package:chess/app/theme.dart';
import 'package:chess/core/about/licenses.dart';
import 'package:chess/core/ads/ads_coordinator.dart';
import 'package:chess/core/analytics/analytics.dart';
import 'package:chess/core/config/app_config.dart';
import 'package:chess/core/notifications/local_notifications.dart';
import 'package:chess/core/platform/apple_services.dart';
import 'package:chess/core/rate/rate_prompt_policy.dart';
import 'package:chess/core/remote_config/remote_config.dart';
import 'package:chess/core/startup/launch_counter.dart';
import 'package:chess/core/startup/optional_step.dart';
import 'package:chess/core/storage/kv_store.dart';
import 'package:chess/features/board/board_theme.dart';
import 'package:chess/features/reminders/reminders.dart';
import 'package:chess/l10n/l10n.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';

/// Контейнер провайдеров — для глобального перехвата ошибок.
ProviderContainer? _app;

void _report(Object e, StackTrace? s, String where) {
  final c = _app;
  if (c != null) reportAppError(c.read(analyticsProvider), e, s, where: where);
}

Future<void> main() async {
  // Нативный кадр запуска уже на экране: отсюда считается порог экрана
  // запуска внутри Flutter (kSplashMinimum).
  final launchedAt = DateTime.now();
  final launch = Stopwatch()..start();
  WidgetsFlutterBinding.ensureInitialized();
  // iOS и macOS: картинка для первого кадра Flutter декодируется, пока идёт
  // остальная подготовка.
  final splashImage =
      splashShownOn(defaultTargetPlatform) ? loadSplashImage(rootBundle) : Future<ui.Image?>.value();

  // Ни одна ошибка не пропадает молча: в консоль и в метрику. Асинхронные
  // (unawaited-цепочки) не роняют приложение.
  FlutterError.onError = (d) {
    FlutterError.presentError(d);
    _report(d.exception, d.stack, d.library ?? 'flutter');
  };
  PlatformDispatcher.instance.onError = (e, s) {
    debugPrint('Необработанная ошибка: $e\n$s');
    _report(e, s, 'async');
    return true;
  };
  if (kReleaseMode) {
    // Вместо серого прямоугольника — пустое место: экран остаётся рабочим.
    ErrorWidget.builder = (_) => const SizedBox.shrink();
  }

  // Портрет закрепляется только там, где в альбомной ряд доски меньше 44 pt:
  // обычный телефон, внешние экраны складных. Складное устройство при
  // раскрытии получает новый экран — правило пересчитывает ChessApp.
  await orientationPolicy.updateFromView(WidgetsBinding.instance.platformDispatcher.views.first);

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarBrightness: Brightness.dark,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  registerAssetLicenses(const {
    'Onest (шрифт)': 'assets/licenses/OFL-Onest.txt',
    'Шахматы (приложение)': 'assets/licenses/GPL-3.0.txt',
    'Шахматы (арт)': 'assets/licenses/art.txt',
    'Stockfish': 'assets/licenses/stockfish.txt',
    'Фигуры cburnett': 'assets/licenses/cburnett.txt',
    'Эффекты Kenney (Particle Pack)': 'assets/licenses/kenney.txt',
    'Forum (шрифт)': 'assets/licenses/OFL-Forum.txt',
    'Marck Script (шрифт)': 'assets/licenses/OFL-MarckScript.txt',
    'Звуки армий (OpenGameArt, CC0)': 'assets/licenses/sounds.txt',
  });

  // Релиз для телефона без ключей магазина (RuStore на Android, App Store на
  // iOS) — не в магазин: вместо игры экран с причиной, чтобы это было видно
  // на первом же запуске. macOS бесплатна — ключей там нет и проверять нечего.
  // Сборка с дев-инструментами нарочно на демо-рекламе — её не проверяем.
  final platform = defaultTargetPlatform;
  if (kReleaseMode &&
      !AppEnv.devTools &&
      (platform == TargetPlatform.android || platform == TargetPlatform.iOS)) {
    final problem = releaseConfigProblem(buildAppConfig(), platform: platform);
    if (problem != null) {
      runApp(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('${releaseProblemTitle(platform)}\n\n$problem'),
              ),
            ),
          ),
        ),
      );
      signalMacFirstFrame();
      return;
    }
  }

  // Без хранилища нет ни прогресса, ни настроек — но и пустой экран хуже:
  // вторая попытка, а если и она не удалась, игра работает без сохранения.
  KvStore kv;
  Object? storageError;
  try {
    await Hive.initFlutter();
    kv = await HiveKvStore.open('app');
  } catch (e) {
    try {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      kv = await HiveKvStore.open('app');
    } catch (e2) {
      storageError = e2;
      kv = MemoryKvStore();
    }
  }

  await optionalStep('счётчик запусков', () => countLaunch(kv));

  // Темы — данные в ассетах: битая тема просто пропадает из списка.
  final themes =
      await optionalStep('темы доски', () => loadBundledThemes(rootBundle)) ?? const {'night': BoardTheme.night};

  // Имя канала уведомлений видно в системных настройках — на языке игры.
  final l = lookupAppLocalizations(
    resolveAppLocale(kv.get<String>('core.locale') ?? 'system', WidgetsBinding.instance.platformDispatcher.locales),
  );
  final container = _app = ProviderContainer(
    overrides: [
      adSessionStartProvider.overrideWithValue(launchedAt),
      appConfigProvider.overrideWithValue(buildAppConfig()),
      kvStoreProvider.overrideWithValue(kv),
      themesProvider.overrideWithValue(themes),
      localNotificationsProvider.overrideWithValue(
        PluginNotifications(channelName: l.notifChannelName, channelDescription: l.notifChannelDescription),
      ),
    ],
  );

  await optionalStep('оценка приложения', () => container.read(ratePromptPolicyProvider).onLaunch());

  final app = UncontrolledProviderScope(
    container: container,
    // iPhone Duo: сторона системной колонки, статус-зона и сгиб — из UIKit.
    // На других платформах провайдер ничего не делает.
    child: const DuoGeometryProvider(child: ChessApp()),
  );
  final splash = await splashImage;
  runApp(splash == null ? app : SplashGate(image: splash, shownFor: launch.elapsed, child: app));
  signalMacFirstFrame();

  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(container.read(trackingConsentProvider).askAtLaunch());
  });

  // Свежий конфиг — после первого кадра: сеть не стоит между запуском и
  // экраном. Рекламы при открытии в игре нет намеренно: раздражает сильнее
  // всего и портит отзывы.
  // Метрика поднимается сразу: сессии и удержание считаются с запуска, а не
  // с первой партии.
  container.read(analyticsProvider).send(const AnalyticsEvent('app_open'));
  if (storageError != null) _report(storageError, null, 'storage');
  unawaited(
    optionalStep(
      'напоминания',
      // База часовых поясов разбирается в главном изоляте — не в первые кадры.
      () => Future<void>.delayed(const Duration(seconds: 2), () => rescheduleReminders(container)),
    ),
  );
  unawaited(optionalStep('удалённый конфиг', () => container.read(remoteConfigProvider.notifier).refresh()));
}
