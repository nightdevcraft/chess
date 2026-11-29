import 'dart:async';

import 'package:adaptive_nav/adaptive_nav.dart';
import 'package:chess/app/env.dart';
import 'package:chess/app/nav/app_nav.dart';
import 'package:chess/app/nav/app_route.dart';
import 'package:chess/app/nav/app_shell.dart';
import 'package:chess/app/nav/duo_frame.dart';
import 'package:chess/app/nav/section_hub.dart';
import 'package:chess/app/orientation_policy.dart';
import 'package:chess/app/theme.dart';
import 'package:chess/core/config/app_config.dart';
import 'package:chess/core/feedback/feedback.dart';
import 'package:chess/core/platform/app_menu.dart';
import 'package:chess/core/remote_config/remote_config.dart';
import 'package:chess/core/settings/core_settings.dart';
import 'package:chess/features/board/board_theme.dart';
import 'package:chess/features/events/seasonal_events.dart';
import 'package:chess/features/progress/achievements.dart';
import 'package:chess/features/progress/progress_provider.dart';
import 'package:chess/features/progress/sticker_image.dart';
import 'package:chess/features/progress/styles_catalog.dart';
import 'package:chess/features/reminders/reminders.dart';
import 'package:chess/features/settings/our_apps.dart';
import 'package:chess/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ChessApp extends ConsumerStatefulWidget {
  const ChessApp({super.key});

  @override
  ConsumerState<ChessApp> createState() => _ChessAppState();
}

class _ChessAppState extends ConsumerState<ChessApp> with WidgetsBindingObserver {
  /// macOS: «Настройки…» (⌘,) в меню приложения открывает раздел настроек.
  late final AppMenuCommands _menu = AppMenuCommands(ref.read(appConfigProvider));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _menu.listen(onSettings: () => _delegate.goBranch(AppBranch.settings));
    _scheduleSeasonMidnight();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _resetSecret(ref.read(remoteConfigProvider).app);
    });
  }

  /// `secretReset` в удалённом конфиге — режим «для своих» выключается у всех.
  void _resetSecret(Map<String, Object?> app) {
    if (kDevTools || !secretReset(app)) return;
    final s = ref.read(coreSettingsProvider.notifier);
    if (ref.read(coreSettingsProvider).unlockAll) s.toggleUnlockAll();
  }

  /// Ушли в фон — прогресс уже сохранён, самое время перепланировать
  /// напоминания под то, что сейчас.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      unawaited(ref.read(remindersProvider)());
    }
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(activeSeasonProvider);
      ref.invalidate(installedOurAppsProvider);
      _scheduleSeasonMidnight();
      unawaited(ref.read(remoteConfigProvider.notifier).refresh());
    } else {
      _seasonMidnight?.cancel();
    }
  }

  Timer? _seasonMidnight;

  void _scheduleSeasonMidnight() {
    _seasonMidnight?.cancel();
    final now = eventClock();
    final midnight = DateTime(now.year, now.month, now.day + 1);
    _seasonMidnight = Timer(midnight.difference(now), () {
      ref.invalidate(activeSeasonProvider);
      _scheduleSeasonMidnight();
    });
  }

  /// Сложили, раскрыли, повернули — новый экран: возможно, ориентацию надо
  /// закрепить или освободить. Складывание — анимация в десятки кадров, и
  /// промежуточные размеры решать ничего не должны: правило — когда размер
  /// устоялся.
  Timer? _metricsSettle;

  @override
  void didChangeMetrics() {
    _metricsSettle?.cancel();
    _metricsSettle = Timer(const Duration(milliseconds: 300), () {
      final views = WidgetsBinding.instance.platformDispatcher.views;
      if (views.isNotEmpty) unawaited(orientationPolicy.updateFromView(views.first, system: _system));
    });
  }

  /// Что adaptive_nav_ios сообщил о системной колонке iPhone Duo: приходит
  /// после первого кадра и при смене позы, и решение об ориентации
  /// пересматривается.
  SystemGeometry? _system;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final system = SystemGeometryScope.maybeOf(context);
    if (system == _system) return;
    _system = system;
    final views = WidgetsBinding.instance.platformDispatcher.views;
    if (views.isNotEmpty) unawaited(orientationPolicy.updateFromView(views.first, system: system));
  }

  /// Раздел поверх меню на iPhone и его перенос при смене раскладки.
  final _hub = SectionHub();

  /// Один делегат на всю жизнь приложения: на нём держится состояние экранов
  /// при повороте планшета и изменении окна.
  late final AdaptiveRouterDelegate<AppRoute> _delegate = AdaptiveRouterDelegate<AppRoute>(
    shellConfig: buildShellConfig(hub: _hub),
    initialState: buildInitialNavState(),
  );

  final _back = RootBackButtonDispatcher();

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _menu.dispose();
    _metricsSettle?.cancel();
    _seasonMidnight?.cancel();
    _delegate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(currentThemeProvider);
    // Только переключатель в настройках: тема доски размер текста не меняет.
    final large = ref.watch(coreSettingsProvider.select((s) => s.largeUi));
    final localeSetting = ref.watch(coreSettingsProvider.select((s) => s.locale));
    ref.listen(remoteConfigProvider.select((c) => c.app), (_, app) => _resetSecret(app));
    ref.listen(progressNewsProvider, (_, news) {
      if (news.isEmpty) return;
      final d = ref.read(progressNewsProvider.notifier).pop();
      if (d == null) return;
      // У каждой панели свой messenger: тост — в той, где идёт действие.
      // Его контекст — внутри MaterialApp, оттуда и язык интерфейса.
      final messenger = _delegate.masterMessenger;
      if (messenger == null || !messenger.mounted) return;
      final l = AppLocalizations.of(messenger.context);
      final lang = messenger.context.lang;
      final parts = [
        for (final id in d.achievements) l.navToastAchievement(achievementById(id)?.title.get(lang) ?? id),
        for (final id in d.styles) l.navToastStyle(collectionItemName(id, ref.read(themesProvider), lang)),
        if (d.hints > 0) l.navToastHints(d.hints),
      ];
      if (parts.isEmpty) return;
      final sticker = [
        for (final id in d.styles)
          if (collectionItem(id)?.kind == CollectionKind.sticker) collectionItem(id)!,
      ].firstOrNull;
      ref.read(gameFeedbackProvider).unlock();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(milliseconds: 2800),
            content: Row(
              children: [
                // Открылся стикер — он сам и есть иконка тоста.
                if (sticker != null)
                  SizedBox.square(dimension: 40, child: StickerImage(sticker))
                else
                  Icon(Icons.emoji_events_rounded, color: theme.accentText),
                const SizedBox(width: 12),
                Expanded(child: Text(parts.join('\n'))),
              ],
            ),
          ),
        );
    });
    return AppNav(
      delegate: _delegate,
      child: BoardThemeScope(
        theme: theme,
        child: MaterialApp.router(
          onGenerateTitle: (context) => context.l10n.appName,
          theme: buildAppTheme(theme, large: large),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: kAppLocales,
          // Язык из настроек; «как в системе» — русский для ru/be/kk/ky,
          // иначе английский.
          locale: localeSetting == 'system' ? null : Locale(localeSetting),
          localeListResolutionCallback: (system, _) => resolveAppLocale('system', system),
          debugShowCheckedModeBanner: false,
          routerDelegate: _delegate,
          backButtonDispatcher: _back,
          // iPhone Duo: раскладка экранов под позу (duo_frame.dart). На
          // остальных устройствах рамка ничего не меняет.
          builder: (context, child) => DuoFrame(
            background: theme.background,
            child: Builder(
              builder: (context) {
                final mq = MediaQuery.of(context);
                final scaled = large
                    ? mq.copyWith(textScaler: TextScaler.linear(mq.textScaler.scale(1) * 1.15))
                    : mq;
                return AnnotatedRegion<SystemUiOverlayStyle>(
                  // Иконки строки состояния под тему: на светлых — тёмные.
                  value: (theme.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
                    statusBarColor: Colors.transparent,
                    systemNavigationBarColor: Colors.transparent,
                  ),
                  child: MediaQuery(
                    data: scaled,
                    // Тема доступна и в маршрутах, и в диалогах.
                    child: SectionHubSync(
                      nav: _delegate,
                      hub: _hub,
                      child: BoardThemeScope(theme: theme, child: child!),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
