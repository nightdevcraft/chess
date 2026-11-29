import 'package:flutter/foundation.dart';

/// Магазин, к которому относится сборка: от него зависят ссылки и подписи
/// («Оценить в RuStore» или «в App Store»).
enum Store { rustore, googlePlay, appStore, none }

/// Как просить оценку после победы.
enum ReviewMethod {
  /// Форма из SDK RuStore, запасной путь — страница игры.
  rustore,

  /// Системное окно оценки Apple.
  storeKit,

  /// Только страница игры в магазине.
  storePage,
}

/// Ссылки на наши другие приложения (Нарды, Шумок) в сборках Apple. Первый
/// выпуск в App Store идёт без них: даже если ссылку App Store впишут в
/// `env.dart`, строки в настройках и карточек под стикерами не будет.
/// Включаем в одном из следующих обновлений. На Android — как было.
const bool kAppleCrossPromo = false;

/// Всё, чем сборки отличаются друг от друга: реклама, метрика, оценка,
/// ссылки на магазин, кросс-промо, секрет «для своих» и бесплатные наборы.
/// Решается один раз, из флага сборки (`CHESS_DIST`) и платформы, в
/// [Distribution.resolve].
///
/// Флаг действует только на своей платформе: `rustore` и `googleplay` — на
/// Android, `appstore` — на iOS. Любое другое сочетание и любая опечатка — сборка
/// без рекламы и метрики. macOS бесплатна при любом флаге.
@immutable
final class Distribution {
  const Distribution({
    this.id = 'none',
    this.store = Store.none,
    this.ads = false,
    this.metrica = false,
    this.review = ReviewMethod.storePage,
    this.trackingPrompt = false,
    this.storePageUrl = '',
    this.rateUrl = '',
    this.shumokUrl = '',
    this.nardyUrl = '',
    this.secretUnlock = false,
    this.packsFree = false,
  });

  /// `rustore`, `googleplay`, `appstore`, `mac` или `none`.
  final String id;

  final Store store;

  /// Реклама РСЯ в магазинной сборке.
  final bool ads;

  /// AppMetrica. Где `false`, SDK метрики не вызывается ни разу.
  final bool metrica;

  final ReviewMethod review;

  /// Спрашивать разрешение на отслеживание (ATT) перед первым показом
  /// рекламы. Только iOS с рекламой.
  final bool trackingPrompt;

  /// Страница игры в магазине: ссылка в тексте, которым делятся стикером.
  /// Пусто — ссылки нет.
  final String storePageUrl;

  /// Пункт «Оценить» в настройках. Пусто — пункта нет.
  final String rateUrl;

  /// Карточка Шумка под стикером «Спать пора». Пусто — карточки нет. В
  /// сборках Apple пусто, пока выключен [kAppleCrossPromo].
  final String shumokUrl;

  /// Нарды: строка в настройках и карточка под стикером «Мат!». Пусто — нет.
  /// В сборках Apple пусто, пока выключен [kAppleCrossPromo].
  final String nardyUrl;

  /// Секрет «для своих» (10 нажатий по версии). Только Android с `rustore`.
  final bool secretUnlock;

  /// Наборы открыты без ролика: на macOS у Яндекса нет SDK рекламы.
  final bool packsFree;

  /// Сборка для магазина с рекламой: её релиз проверяется на боевые ключи.
  bool get isStoreBuild => ads;

  /// Сборки без флага, с опечаткой или на чужой платформе.
  static const Distribution none = Distribution();

  /// [flag] — значение `CHESS_DIST`. [appStoreId] и ссылки App Store — из
  /// App Store Connect; пока они пустые, ссылок на App Store нет.
  static Distribution resolve({
    required String flag,
    required TargetPlatform platform,
    required String packageName,
    String appStoreId = '',
    String shumokAppStoreUrl = '',
    String shumokRuStoreUrl = '',
    String nardyAppStoreUrl = '',
    String nardyRuStoreUrl = '',
  }) {
    final appStorePage = appStoreId.isEmpty ? '' : 'https://apps.apple.com/app/id$appStoreId';
    final appStoreRate = appStorePage.isEmpty ? '' : '$appStorePage?action=write-review';
    switch (platform) {
      case TargetPlatform.android:
        // Будущая сборка для Google Play: пока без рекламы и метрики, но
        // ссылки на магазин без известного установщика ведут в Google Play
        // (см. `storeUrlsFor`).
        if (flag == 'googleplay') {
          return const Distribution(id: 'googleplay', store: Store.googlePlay);
        }
        final store = flag == 'rustore';
        final page = 'https://www.rustore.ru/catalog/app/$packageName';
        return Distribution(
          id: store ? 'rustore' : 'none',
          store: Store.rustore,
          ads: store,
          metrica: store,
          review: ReviewMethod.rustore,
          storePageUrl: page,
          rateUrl: page,
          shumokUrl: shumokRuStoreUrl,
          nardyUrl: nardyRuStoreUrl,
          secretUnlock: store,
        );
      case TargetPlatform.iOS:
        final store = flag == 'appstore';
        const promo = kAppleCrossPromo;
        return Distribution(
          id: store ? 'appstore' : 'none',
          store: Store.appStore,
          ads: store,
          metrica: store,
          review: ReviewMethod.storeKit,
          trackingPrompt: store,
          storePageUrl: appStorePage,
          rateUrl: appStoreRate,
          shumokUrl: promo ? shumokAppStoreUrl : '',
          nardyUrl: promo ? nardyAppStoreUrl : '',
        );
      case TargetPlatform.macOS:
        const promo = kAppleCrossPromo;
        return Distribution(
          id: 'mac',
          store: Store.appStore,
          review: ReviewMethod.storeKit,
          storePageUrl: appStorePage,
          rateUrl: appStoreRate,
          shumokUrl: promo ? shumokAppStoreUrl : '',
          nardyUrl: promo ? nardyAppStoreUrl : '',
          packsFree: true,
        );
      case TargetPlatform.fuchsia:
      case TargetPlatform.linux:
      case TargetPlatform.windows:
        return none;
    }
  }

  @override
  String toString() => 'Distribution($id, ads: $ads, metrica: $metrica)';
}
