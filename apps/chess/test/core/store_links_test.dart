import 'package:chess/core/config/distribution.dart';
import 'package:chess/core/platform/store_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const pkg = 'ru.nightdevcraft.chess';
  const rustore = ['https://www.rustore.ru/catalog/app/$pkg'];
  const play = ['market://details?id=$pkg', 'https://play.google.com/store/apps/details?id=$pkg'];

  List<String> android(String? installer, Store build) =>
      storeUrlsFor(pkg, platform: TargetPlatform.android, installer: installer, build: build);

  test('Android: магазин-установщик важнее сборки', () {
    expect(android(kRuStoreInstaller, Store.googlePlay), rustore);
    expect(android(kGooglePlayInstaller, Store.rustore), play);
  });

  test('Android: установщик неизвестен — по сборке', () {
    expect(android(null, Store.rustore), rustore);
    expect(android('com.example.files', Store.rustore), rustore);
    expect(android(null, Store.none), rustore);
    expect(android(null, Store.googlePlay), play);
  });

  test('Apple: по Apple ID; без ID ссылки нет', () {
    expect(storeUrlsFor('123', platform: TargetPlatform.iOS), ['https://apps.apple.com/app/id123']);
    expect(storeUrlsFor('', platform: TargetPlatform.iOS), isEmpty);
    expect(storeUrlsFor(pkg, platform: TargetPlatform.linux), isEmpty);
  });

  test('сборка googleplay — магазин Google Play, без рекламы', () {
    final d = Distribution.resolve(flag: 'googleplay', platform: TargetPlatform.android, packageName: pkg);
    expect(d.store, Store.googlePlay);
    expect(d.ads, isFalse);
  });
}
