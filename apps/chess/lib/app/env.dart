import 'package:chess/core/config/app_config.dart';
import 'package:flutter/foundation.dart';

/// Единственное место, где читается `--dart-define`. Настоящие ID рекламных
/// блоков и ключ метрики в репозитории не лежат: они в
/// `.vscode/defines/rustore.local.json` (в .gitignore).
abstract final class AppEnv {
  /// `rustore`, `appstore` — сборки с рекламой (одинаковой).
  /// Любое другое значение — без рекламы: опечатка в команде не должна
  /// включать рекламу.
  static const String distribution = String.fromEnvironment('CHESS_DIST', defaultValue: 'default');

  static const String adRewarded = String.fromEnvironment('CHESS_AD_REWARDED', defaultValue: DemoAdUnits.rewarded);
  static const String adInterstitial = String.fromEnvironment(
    'CHESS_AD_INTERSTITIAL',
    defaultValue: DemoAdUnits.interstitial,
  );
  static const String adAppOpen = String.fromEnvironment('CHESS_AD_APP_OPEN', defaultValue: DemoAdUnits.appOpen);
  static const String adBanner = String.fromEnvironment('CHESS_AD_BANNER', defaultValue: DemoAdUnits.banner);

  static const String metricaKey = String.fromEnvironment('CHESS_METRICA_KEY');

  /// Числовой id в App Store — для ссылок «Оценить» и «Поделиться» на iOS.
  static const String appStoreId = String.fromEnvironment('CHESS_APPSTORE_ID');

  static const String remoteConfigUrl = String.fromEnvironment('CHESS_REMOTE_CONFIG_URL');

  /// Дев-инструменты (например, «завершить партию» в меню партии) в
  /// release-сборке: `--dart-define=CHESS_DEV=true`. В debug и profile они
  /// есть всегда, в сборку для магазина этот флаг не передавать.
  static const bool devTools = bool.fromEnvironment('CHESS_DEV');
}

/// Показывать ли дев-инструменты.
bool get kDevTools => debugDevToolsOverride ?? (!kReleaseMode || AppEnv.devTools);

/// Голден-тесты снимают экраны без дев-инструментов: так снимки совпадают с
/// тем, что увидят игроки.
@visibleForTesting
bool? debugDevToolsOverride;

/// Что не так с конфигурацией релизной сборки для RuStore, или `null`.
///
/// Без `--dart-define-from-file=…rustore.local.json` релиз молча уходит с
/// демо-рекламой (ноль дохода) или вовсе без рекламы и метрики. Такая сборка
/// должна падать на первом же запуске на телефоне, а не попасть в магазин.
String? releaseConfigProblem(AppConfig c, {required String distribution}) {
  if (distribution != 'rustore' && distribution != 'appstore') {
    return 'CHESS_DIST=$distribution: сборка без рекламы. Собирать с '
        '--dart-define-from-file=.vscode/defines/rustore.local.json (или appstore.local.json)';
  }
  final u = c.adUnits;
  for (final id in [u.rewarded, u.interstitial, u.banner]) {
    if (id.isEmpty || id.startsWith('demo-')) return 'Рекламный блок не задан: $id';
  }
  if (c.metricaApiKey.isEmpty) return 'Не задан CHESS_METRICA_KEY';
  if (distribution == 'appstore' && c.appStoreId.isEmpty) {
    return 'Не задан CHESS_APPSTORE_ID: «Оценить» и «Поделиться» вели бы в RuStore';
  }
  return null;
}

/// Версия приложения; держать в согласии с `pubspec.yaml`.
const String kAppVersion = '1.0.0';

/// Сборки с дев-инструментами (debug, profile, `CHESS_DEV=true`) всегда
/// показывают демо-рекламу Яндекса и не шлют метрику, даже если им передали
/// боевые ключи: на своём телефоне тестируем без риска для кабинета РСЯ и без
/// мусора в статистике.
AppConfig buildAppConfig() => AppConfig(
  appName: 'Шахматы',
  packageName: 'ru.nightdevcraft.chess',
  version: kAppVersion,
  channelPrefix: 'chess',
  privacyPolicyUrl: 'https://nightdevcraft.ru/chess/privacy',
  supportEmail: 'nightdevcraft@yandex.ru',
  appStoreId: AppEnv.appStoreId,
  // Дев-сборки — на демо-роликах: наборы открываются роликами, их надо
  // проверять и без боевых ключей.
  adsEnabled: AppEnv.distribution == 'rustore' || AppEnv.distribution == 'appstore' || kDevTools,
  // Магазинные сборки (RuStore, App Store) — вся реклама; дев-сборка без
  // CHESS_DIST — только ролики, чтобы межстраничная не мешала отладке.
  rewardedOnly: AppEnv.distribution != 'rustore' && AppEnv.distribution != 'appstore',
  adUnits: kDevTools
      ? const AdUnits()
      : const AdUnits(
          rewarded: AppEnv.adRewarded,
          interstitial: AppEnv.adInterstitial,
          appOpen: AppEnv.adAppOpen,
          banner: AppEnv.adBanner,
        ),
  metricaApiKey: kDevTools ? '' : AppEnv.metricaKey,
  remoteConfigUrl: AppEnv.remoteConfigUrl,
);
