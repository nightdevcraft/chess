import 'package:chess/core/config/app_config.dart';
import 'package:chess/features/progress/styles_catalog.dart' show kShumokUrl, kShumokAppStoreUrl;
import 'package:chess/features/promo/cross_promo.dart' show kNardyUrl;
import 'package:flutter/foundation.dart';

/// Единственное место, где читается `--dart-define`. Настоящие ID рекламных
/// блоков и ключ метрики в репозитории не лежат: они в
/// `.vscode/defines/<rustore|appstore>.local.json` (в .gitignore).
abstract final class AppEnv {
  /// `rustore` — Android с рекламой, `appstore` — iOS с рекламой. Любое
  /// другое значение, флаг с чужой платформы и macOS — без рекламы:
  /// опечатка в команде не должна включать рекламу (см. [Distribution]).
  static const String distribution = String.fromEnvironment('CHESS_DIST', defaultValue: 'default');

  /// Секрет «для своих» есть только в сборке для RuStore. Константа: в
  /// сборках Apple компилятор вырезает код жеста целиком.
  static const bool secretUnlockBuild = distribution == 'rustore';

  /// Внутренняя тестовая сборка iOS: релиз с демо-рекламой и без метрики
  /// разрешён, в настройках пометка «Демо-ключи». В магазин не отправлять.
  /// На Android флаг ничего не делает: там проверка ключей прежняя.
  static const bool allowDemo = bool.fromEnvironment('CHESS_ALLOW_DEMO');

  static const String adRewarded = String.fromEnvironment('CHESS_AD_REWARDED', defaultValue: DemoAdUnits.rewarded);
  static const String adInterstitial = String.fromEnvironment(
    'CHESS_AD_INTERSTITIAL',
    defaultValue: DemoAdUnits.interstitial,
  );
  static const String adBanner = String.fromEnvironment('CHESS_AD_BANNER', defaultValue: DemoAdUnits.banner);

  static const String metricaKey = String.fromEnvironment('CHESS_METRICA_KEY');

  /// Пусто или не задан — [kRemoteConfigUrl].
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

/// Жест секрета на экране настроек. В release — только константа сборки,
/// чтобы в сборках Apple код жеста вырезался; тесты подменяют её через
/// [debugSecretUnlockOverride].
bool get secretUnlockGesture {
  if (kReleaseMode) return AppEnv.secretUnlockBuild;
  return debugSecretUnlockOverride ?? AppEnv.secretUnlockBuild;
}

@visibleForTesting
bool? debugSecretUnlockOverride;

/// App Store Connect → приложение → «Apple ID» (только цифры). Пока пусто,
/// пункта «Оценить» на iOS и macOS нет, а в тексте стикера нет ссылки.
const String kAppStoreId = '';

/// Нарды в App Store (`https://apps.apple.com/app/id…`). Пока пусто, в
/// сборках Apple Нард нет ни в настройках, ни под стикером «Мат!».
const String kNardyAppStoreUrl = '';

/// Магазин, ради которого собирается релиз на этой платформе: для текста
/// экрана с причиной.
String _storeName(TargetPlatform p) => p == TargetPlatform.iOS ? 'App Store' : 'RuStore';
String _definesFile(TargetPlatform p) => p == TargetPlatform.iOS ? 'appstore' : 'rustore';

/// Что не так с конфигурацией релизной сборки для магазина, или `null`.
///
/// Без `--dart-define-from-file=…<rustore|appstore>.local.json` релиз молча
/// уходит с демо-рекламой (ноль дохода) или вовсе без рекламы и метрики.
/// Такая сборка должна падать на первом же запуске на телефоне, а не попасть
/// в магазин. [AppConfig.allowDemo] разрешает демо-блоки и пустой ключ
/// метрики, но не сборку без флага магазина, и только на iOS.
String? releaseConfigProblem(AppConfig c, {required TargetPlatform platform}) {
  if (!c.distribution.isStoreBuild) {
    return 'CHESS_DIST=${AppEnv.distribution}: сборка без рекламы. Собирать с '
        '--dart-define-from-file=.vscode/defines/${_definesFile(platform)}.local.json';
  }
  if (c.allowDemo && platform == TargetPlatform.iOS) return null;
  final u = c.adUnits;
  for (final id in [u.rewarded, u.interstitial, u.banner]) {
    if (id.isEmpty || id.startsWith('demo-')) return 'Рекламный блок не задан: $id';
  }
  if (c.metricaApiKey.isEmpty) return 'Не задан CHESS_METRICA_KEY';
  return null;
}

/// Заголовок экрана с причиной: «Сборка собрана без ключей RuStore.»
String releaseProblemTitle(TargetPlatform platform) => 'Сборка собрана без ключей ${_storeName(platform)}.';

/// Версия приложения и номер сборки; держать в согласии с `version:` в
/// `pubspec.yaml` (`1.0.0+1`). Сверяет `test/app_env_test.dart`.
const String kAppVersion = '1.0.0';
const int kAppBuild = 1;

/// Боевой удалённый конфиг (`docs/config/config.json` в репозитории). Им же
/// пользуется сборка без `--dart-define` или с пустым адресом.
const String kRemoteConfigUrl = 'https://nightdevcraft.ru/chess/config.json';

/// Адрес удалённого конфига: из `CHESS_REMOTE_CONFIG_URL`, пусто —
/// [kRemoteConfigUrl].
String remoteConfigUrlFor({String define = AppEnv.remoteConfigUrl}) =>
    define.trim().isEmpty ? kRemoteConfigUrl : define.trim();

/// Сборки с дев-инструментами (debug, profile, `CHESS_DEV=true`) всегда
/// показывают демо-рекламу Яндекса и не шлют метрику, даже если им передали
/// боевые ключи: на своём телефоне тестируем без риска для кабинета РСЯ и без
/// мусора в статистике.
AppConfig buildAppConfig({TargetPlatform? platform, bool allowDemo = AppEnv.allowDemo}) {
  final target = platform ?? defaultTargetPlatform;
  final distribution = Distribution.resolve(
    flag: AppEnv.distribution,
    platform: target,
    packageName: _packageName,
    appStoreId: kAppStoreId,
    shumokAppStoreUrl: kShumokAppStoreUrl,
    shumokRuStoreUrl: kShumokUrl,
    nardyAppStoreUrl: kNardyAppStoreUrl,
    nardyRuStoreUrl: kNardyUrl,
  );
  // Ролики за награду есть и в дев-сборках на телефоне (демо-блоки): наборы
  // открываются роликами, их надо проверять и без боевых ключей. На Mac SDK
  // рекламы нет вовсе.
  final phone = target == TargetPlatform.android || target == TargetPlatform.iOS;
  return AppConfig(
    appName: 'Шахматы',
    packageName: _packageName,
    version: kAppVersion,
    build: kAppBuild,
    channelPrefix: 'chess',
    privacyPolicyUrl: 'https://nightdevcraft.ru/chess/privacy',
    supportEmail: 'nightdevcraft@yandex.ru',
    distribution: distribution,
    // Демо-ключи — только для внутренних тестов на iOS.
    allowDemo: allowDemo && target == TargetPlatform.iOS,
    adsEnabled: distribution.ads || (kDevTools && phone),
    // Магазинные сборки — вся реклама; дев-сборка без CHESS_DIST — только
    // ролики, чтобы межстраничная не мешала отладке.
    rewardedOnly: !distribution.ads,
    adUnits: kDevTools
        ? const AdUnits()
        : const AdUnits(rewarded: AppEnv.adRewarded, interstitial: AppEnv.adInterstitial, banner: AppEnv.adBanner),
    metricaApiKey: kDevTools || !distribution.metrica ? '' : AppEnv.metricaKey,
    remoteConfigUrl: remoteConfigUrlFor(),
    appStoreId: kAppStoreId,
  );
}

const String _packageName = 'ru.nightdevcraft.chess';
