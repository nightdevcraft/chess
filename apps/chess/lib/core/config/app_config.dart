import 'package:chess/core/config/distribution.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

export 'package:chess/core/config/distribution.dart';

/// Демо-блоки Яндекса: всегда отдают тестовую рекламу и ничего не
/// зарабатывают. Настоящие идентификаторы в репозитории не лежат.
abstract final class DemoAdUnits {
  static const String rewarded = 'demo-rewarded-yandex';
  static const String interstitial = 'demo-interstitial-yandex';
  static const String banner = 'demo-banner-yandex';
}

final class AdUnits {
  const AdUnits({
    this.rewarded = DemoAdUnits.rewarded,
    this.interstitial = DemoAdUnits.interstitial,
    this.banner = DemoAdUnits.banner,
  });

  final String rewarded;
  final String interstitial;
  final String banner;
}

/// Всё, чем обвязка отличается от приложения к приложению. `lib/core/` ничего
/// не знает о конкретной игре: имена, ссылки и идентификаторы приходят сюда.
final class AppConfig {
  const AppConfig({
    required this.appName,
    required this.packageName,
    required this.version,
    this.build = 0,
    required this.channelPrefix,
    required this.privacyPolicyUrl,
    this.termsOfUseUrl = '',
    this.distribution = Distribution.none,
    this.allowDemo = false,
    this.adsEnabled = false,
    this.rewardedOnly = false,
    this.adUnits = const AdUnits(),
    this.metricaApiKey = '',
    this.remoteConfigUrl = '',
    this.supportEmail = '',
    this.appStoreId = '',
  });

  final String appName;

  /// applicationId, он же идентификатор в RuStore и bundle ID у Apple.
  final String packageName;

  final String version;

  /// Номер сборки (`+N` в pubspec: versionCode, CFBundleVersion). По нему
  /// плашка обновления сравнивает с конфигом; 0 — неизвестен, плашки нет.
  final int build;

  /// Префикс имён платформенных каналов: `<prefix>/links`.
  final String channelPrefix;

  final String privacyPolicyUrl;
  final String termsOfUseUrl;

  /// Реклама, метрика, оценка, ссылки на магазин — по сборке и платформе.
  final Distribution distribution;

  /// Внутренняя тестовая сборка с демо-ключами (`CHESS_ALLOW_DEMO=true`):
  /// релиз без боевых ключей разрешён, в настройках видна пометка.
  final bool allowDemo;

  /// Реклама РСЯ: в магазинной сборке ([Distribution.ads]) и в дев-сборках
  /// на телефоне (демо-ролики, см. `buildAppConfig`).
  final bool adsEnabled;

  /// Только ролики с вознаграждением (по нажатию игрока): без межстраничной
  /// и баннеров. Так в дев-сборках без CHESS_DIST.
  final bool rewardedOnly;
  final AdUnits adUnits;

  /// Пусто — метрика работает заглушкой.
  final String metricaApiKey;

  /// Адрес JSON удалённого конфига. Пусто — только значения по умолчанию.
  final String remoteConfigUrl;

  final String supportEmail;

  /// Apple ID приложения в App Store (только цифры). Пусто — ссылок на
  /// App Store нет.
  final String appStoreId;

  /// Магазин, из которого стоит приложение. Им подписаны «Оценить в …».
  String get storeName => distribution.store == Store.appStore ? 'App Store' : 'RuStore';

  /// Страница игры в магазине — в «Поделиться» стикером. Пусто — ссылки нет
  /// (App Store до выпуска).
  String get storePageUrl => distribution.storePageUrl;

  /// Куда ведёт «Оценить»: в App Store — сразу форма отзыва. Пусто — пункта
  /// нет.
  String get rateUrl => distribution.rateUrl;

  bool get hasTermsOfUse => termsOfUseUrl.isNotEmpty;
}

/// Подменяется в `main` значением из `AppEnv`.
final appConfigProvider = Provider<AppConfig>((ref) => throw UnimplementedError('appConfigProvider не переопределён'));
