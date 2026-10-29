import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Демо-блоки Яндекса: всегда отдают тестовую рекламу и ничего не
/// зарабатывают. Настоящие идентификаторы в репозитории не лежат.
abstract final class DemoAdUnits {
  static const String rewarded = 'demo-rewarded-yandex';
  static const String interstitial = 'demo-interstitial-yandex';
  static const String appOpen = 'demo-appopenad-yandex';
  static const String banner = 'demo-banner-yandex';
}

final class AdUnits {
  const AdUnits({
    this.rewarded = DemoAdUnits.rewarded,
    this.interstitial = DemoAdUnits.interstitial,
    this.appOpen = DemoAdUnits.appOpen,
    this.banner = DemoAdUnits.banner,
  });

  final String rewarded;
  final String interstitial;
  final String appOpen;
  final String banner;
}

/// Всё, чем обвязка отличается от приложения к приложению. `lib/core/` ничего
/// не знает о конкретной игре: имена, ссылки и идентификаторы приходят сюда.
final class AppConfig {
  const AppConfig({
    required this.appName,
    required this.packageName,
    required this.version,
    required this.channelPrefix,
    required this.privacyPolicyUrl,
    this.termsOfUseUrl = '',
    this.adsEnabled = false,
    this.rewardedOnly = false,
    this.adUnits = const AdUnits(),
    this.metricaApiKey = '',
    this.remoteConfigUrl = '',
    this.supportEmail = '',
    this.appStoreId = '',
    this.platform,
  });

  final String appName;

  /// applicationId, он же идентификатор в RuStore.
  final String packageName;

  final String version;

  /// Префикс имён платформенных каналов: `<prefix>/links`.
  final String channelPrefix;

  final String privacyPolicyUrl;
  final String termsOfUseUrl;

  /// Реклама есть в сборках для RuStore и App Store.
  final bool adsEnabled;

  /// Только ролики с вознаграждением (по нажатию игрока): без межстраничной,
  /// рекламы при открытии и баннеров. Так в дев-сборках без CHESS_DIST.
  final bool rewardedOnly;
  final AdUnits adUnits;

  /// Пусто — метрика работает заглушкой.
  final String metricaApiKey;

  /// Адрес JSON удалённого конфига. Пусто — только значения по умолчанию.
  final String remoteConfigUrl;

  final String supportEmail;

  /// Числовой id приложения в App Store (`apps.apple.com/app/id…`).
  /// Пусто — ещё не заведено, на iOS ссылки ведут в RuStore.
  final String appStoreId;

  /// Платформа для ссылок на магазин; `null` — текущая.
  final TargetPlatform? platform;

  bool get _apple {
    final p = platform ?? defaultTargetPlatform;
    return appStoreId.isNotEmpty && (p == TargetPlatform.iOS || p == TargetPlatform.macOS);
  }

  /// Магазин, из которого стоит приложение: на iOS и macOS — App Store,
  /// иначе — RuStore. Им подписаны «Оценить в …» и ссылки «Поделиться».
  String get storeName => _apple ? 'App Store' : 'RuStore';

  /// Страница приложения в магазине — в «Поделиться» стикером.
  String get storePageUrl =>
      _apple ? 'https://apps.apple.com/app/id$appStoreId' : 'https://www.rustore.ru/catalog/app/$packageName';

  /// Куда ведёт «Оценить»: в App Store — сразу форма отзыва.
  String get rateUrl => _apple ? '$storePageUrl?action=write-review' : storePageUrl;

  bool get hasTermsOfUse => termsOfUseUrl.isNotEmpty;
}

/// Подменяется в `main` значением из `AppEnv`.
final appConfigProvider = Provider<AppConfig>((ref) => throw UnimplementedError('appConfigProvider не переопределён'));
