import 'package:chess/core/config/app_config.dart';
import 'package:chess/core/platform/external_links.dart';
import 'package:chess/core/remote_config/app_update.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Установщик — клиент RuStore.
const String kRuStoreInstaller = 'ru.vk.store';

/// Установщик — Google Play.
const String kGooglePlayInstaller = 'com.android.vending';

/// Адреса страницы приложения в магазине, по порядку попыток: следующий —
/// если предыдущий открыть нечем. Пусто — ссылки нет.
///
/// [packageOrAppId] — пакет на Android, Apple ID (цифры) у Apple.
/// Android ведёт в магазин, из которого Шахматы установлены ([installer]); не
/// знаем откуда (вручную, из IDE) — в магазин сборки [build]: Google Play
/// для сборки под Google Play, иначе RuStore.
List<String> storeUrlsFor(
  String packageOrAppId, {
  required TargetPlatform platform,
  String? installer,
  Store build = Store.none,
}) {
  final id = packageOrAppId.trim();
  if (id.isEmpty) return const [];
  switch (platform) {
    case TargetPlatform.android:
      final googlePlay = switch (installer) {
        kRuStoreInstaller => false,
        kGooglePlayInstaller => true,
        _ => build == Store.googlePlay,
      };
      return googlePlay
          ? ['market://details?id=$id', 'https://play.google.com/store/apps/details?id=$id']
          // Веб-адрес RuStore открывается в клиенте RuStore, если он стоит.
          : ['https://www.rustore.ru/catalog/app/$id'];
    case TargetPlatform.iOS:
    case TargetPlatform.macOS:
      return ['https://apps.apple.com/app/id$id'];
    case TargetPlatform.fuchsia:
    case TargetPlatform.linux:
    case TargetPlatform.windows:
      return const [];
  }
}

/// Адреса карточки Шахмат для плашки обновления, по порядку попыток. Правила
/// Шумка (`StoreRouter`):
///
/// - Android: магазин — установщик; неизвестен — `default_store` из
///   конфига, без него — по сборке [build]. Выбран Google Play, а его `url`
///   в конфиге пуст — приложения там нет, ведём в RuStore. Пустой `url`
///   магазина — адрес, который строит [storeUrlsFor].
/// - iOS: [appStoreUrlFor]. Пусто — вести некуда.
List<String> updateStoreUrls(
  PlatformUpdate info, {
  required String package,
  required String appStoreId,
  required TargetPlatform platform,
  String? installer,
  Store build = Store.none,
}) {
  switch (platform) {
    case TargetPlatform.android:
      String url(String store) => info.stores[store]?.url ?? '';
      final store = switch (installer) {
        kRuStoreInstaller => Store.rustore,
        kGooglePlayInstaller => Store.googlePlay,
        _ => switch (info.defaultStore) {
          'rustore' => Store.rustore,
          'googleplay' => Store.googlePlay,
          _ => build == Store.googlePlay ? Store.googlePlay : Store.rustore,
        },
      };
      if (store == Store.googlePlay && url('googleplay').isNotEmpty) {
        return ['market://details?id=$package', url('googleplay')];
      }
      final rustore = url('rustore');
      return rustore.isNotEmpty
          ? [rustore]
          : storeUrlsFor(package, platform: platform, installer: kRuStoreInstaller);
    case TargetPlatform.iOS:
      final url = appStoreUrlFor(info, appStoreId);
      return url.isEmpty ? const [] : [url];
    case TargetPlatform.macOS:
    case TargetPlatform.fuchsia:
    case TargetPlatform.linux:
    case TargetPlatform.windows:
      return const [];
  }
}

/// Открыть страницу приложения в магазине: «Наши приложения», плашка
/// обновления, карточки Шумка и Нард под стикерами.
final class StoreLinks {
  StoreLinks({required this.links, required this.build, required this.platform});

  final ExternalLinks links;
  final Store build;
  final TargetPlatform platform;

  Future<String?>? _installer;

  /// Установщик не меняется, пока приложение запущено: спрашиваем один раз.
  Future<String?> _installerPackage() =>
      _installer ??= platform == TargetPlatform.android ? links.installerPackage() : Future.value();

  /// Адреса для [packageOrAppId] по установщику Шахмат и сборке.
  Future<List<String>> storeUrlFor(String packageOrAppId) async =>
      storeUrlsFor(packageOrAppId, platform: platform, installer: await _installerPackage(), build: build);

  /// `false` — открыть нечем. Ошибки не выбрасывает.
  Future<bool> open(String packageOrAppId) async {
    try {
      return await _openFirst(await storeUrlFor(packageOrAppId));
    } catch (_) {
      return false;
    }
  }

  /// Карточка Шахмат по плашке обновления, см. [updateStoreUrls].
  Future<bool> openUpdate(PlatformUpdate info, {required String package, required String appStoreId}) async {
    try {
      return await _openFirst(updateStoreUrls(
        info,
        package: package,
        appStoreId: appStoreId,
        platform: platform,
        installer: await _installerPackage(),
        build: build,
      ));
    } catch (_) {
      return false;
    }
  }

  Future<bool> _openFirst(List<String> urls) async {
    for (final url in urls) {
      if (await links.open(url)) return true;
    }
    return false;
  }
}

final storeLinksProvider = Provider<StoreLinks>(
  (ref) => StoreLinks(
    links: ref.watch(externalLinksProvider),
    build: ref.watch(appConfigProvider).distribution.store,
    platform: defaultTargetPlatform,
  ),
);
