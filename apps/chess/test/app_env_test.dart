import 'dart:io';

import 'package:chess/app/env.dart';
import 'package:chess/core/config/app_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('версия в env.dart совпадает с pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final m = RegExp(r'^version:\s*([0-9.]+)\+', multiLine: true).firstMatch(pubspec);
    expect(m?.group(1), kAppVersion);
  });

  test('ссылки магазина: iOS с id — App Store, иначе RuStore', () {
    AppConfig c(TargetPlatform p, String id) => AppConfig(
      appName: 'Шахматы',
      packageName: 'ru.nightdevcraft.chess',
      version: kAppVersion,
      channelPrefix: 'chess',
      privacyPolicyUrl: 'https://example.com',
      appStoreId: id,
      platform: p,
    );
    expect(c(TargetPlatform.iOS, '123').storePageUrl, 'https://apps.apple.com/app/id123');
    expect(c(TargetPlatform.iOS, '123').rateUrl, 'https://apps.apple.com/app/id123?action=write-review');
    expect(c(TargetPlatform.iOS, '123').storeName, 'App Store');
    expect(c(TargetPlatform.android, '123').storePageUrl, 'https://www.rustore.ru/catalog/app/ru.nightdevcraft.chess');
    expect(c(TargetPlatform.iOS, '').storeName, 'RuStore');
  });

  group('проверка релизной сборки', () {
    AppConfig config({String unit = 'R-M-1-2', String metrica = 'key', String appStoreId = ''}) => AppConfig(
      appName: 'Нарды',
      packageName: 'ru.nightdevcraft.nardy',
      version: kAppVersion,
      channelPrefix: 'nardy',
      privacyPolicyUrl: 'https://example.com',
      adsEnabled: true,
      adUnits: AdUnits(rewarded: unit, interstitial: unit, appOpen: unit, banner: unit),
      metricaApiKey: metrica,
      appStoreId: appStoreId,
    );

    test('всё задано — сборку можно выпускать', () {
      expect(releaseConfigProblem(config(), distribution: 'rustore'), isNull);
    });

    test('App Store: нужны все блоки, как в RuStore', () {
      expect(
        releaseConfigProblem(
          const AppConfig(
            appName: 'Шахматы',
            packageName: 'ru.nightdevcraft.chess',
            version: kAppVersion,
            channelPrefix: 'chess',
            privacyPolicyUrl: 'https://example.com',
            adsEnabled: true,
            adUnits: AdUnits(rewarded: 'R-M-1-2'),
            metricaApiKey: 'key',
          ),
          distribution: 'appstore',
        ),
        isNotNull,
      );
      expect(releaseConfigProblem(config(), distribution: 'appstore'), isNotNull, reason: 'нет id App Store');
      expect(releaseConfigProblem(config(appStoreId: '6700000000'), distribution: 'appstore'), isNull,
      );
    });

    test('без CHESS_DIST=rustore — проблема', () {
      expect(releaseConfigProblem(config(), distribution: 'default'), isNotNull);
    });

    test('демо-блоки рекламы — проблема', () {
      expect(
        releaseConfigProblem(
          const AppConfig(
            appName: 'Нарды',
            packageName: 'ru.nightdevcraft.nardy',
            version: kAppVersion,
            channelPrefix: 'nardy',
            privacyPolicyUrl: 'https://example.com',
            metricaApiKey: 'key',
          ),
          distribution: 'rustore',
        ),
        isNotNull,
      );
    });

    test('без ключа метрики — проблема', () {
      expect(releaseConfigProblem(config(metrica: ''), distribution: 'rustore'), isNotNull);
    });
  });
}
