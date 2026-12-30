import 'dart:io';

import 'package:chess/app/env.dart';
import 'package:chess/core/config/app_config.dart';
import 'package:chess/features/progress/styles_catalog.dart' show kShumokUrl;
import 'package:chess/features/promo/cross_promo.dart' show NardyPromoPlace, kNardyUrl, nardyPromoAt;
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Сверяются и версия, и номер сборки: по номеру сборки плашка обновления
  // сравнивает себя с удалённым конфигом. Строка `version:` без `+N` — тоже
  // ошибка, а не повод пропустить сверку.
  String? pubspecVersion(String pubspec) =>
      RegExp(r'^version:\s*(\S+)\s*$', multiLine: true).firstMatch(pubspec)?.group(1);

  test('версия и сборка в env.dart совпадают с pubspec.yaml', () {
    final source = File('pubspec.yaml').readAsStringSync();
    expect(source, contains('name: chess'));
    expect(pubspecVersion(source), '$kAppVersion+$kAppBuild');
  });

  test('расхождение версии или номера сборки сверку ломает', () {
    expect(pubspecVersion('name: chess\nversion: 1.0.3+4\n'), '1.0.3+4');
    expect(pubspecVersion('name: chess\nversion: 1.0.4+7\n'), isNot('1.0.3+7'));
    expect(pubspecVersion('name: chess\nversion: 1.0.4+8\n'), isNot('1.0.4+7'));
    expect(pubspecVersion('name: chess\nversion: 1.0.4\n'), isNot('1.0.4+7'));
  });

  Distribution dist(String flag, TargetPlatform p, {String appStoreId = '', String shumok = '', String nardy = ''}) =>
      Distribution.resolve(
        flag: flag,
        platform: p,
        packageName: 'ru.nightdevcraft.chess',
        appStoreId: appStoreId,
        shumokAppStoreUrl: shumok,
        shumokRuStoreUrl: kShumokUrl,
        nardyAppStoreUrl: nardy,
        nardyRuStoreUrl: kNardyUrl,
      );

  group('матрица «платформа × флаг»', () {
    const android = TargetPlatform.android;
    const ios = TargetPlatform.iOS;
    const mac = TargetPlatform.macOS;
    // Флаги, которыми можно ошибиться: чужой магазин, регистр, пробел, пусто.
    const flags = ['rustore', 'appstore', 'default', '', 'RuStore', 'rustore ', 'app_store', 'mac', 'macappstore'];

    test('реклама и метрика — только у своего флага на своей платформе', () {
      for (final p in [android, ios, mac, TargetPlatform.windows, TargetPlatform.linux]) {
        for (final f in flags) {
          final d = dist(f, p);
          final expected = (p == android && f == 'rustore') || (p == ios && f == 'appstore');
          expect(d.ads, expected, reason: '$p × «$f»: реклама');
          expect(d.metrica, expected, reason: '$p × «$f»: метрика');
          expect(d.isStoreBuild, expected, reason: '$p × «$f»');
        }
      }
    });

    test('ATT — только iOS с рекламой', () {
      for (final p in [android, ios, mac]) {
        for (final f in flags) {
          expect(dist(f, p).trackingPrompt, p == ios && f == 'appstore', reason: '$p × «$f»');
        }
      }
    });

    test('секрет — только Android с rustore', () {
      for (final p in [android, ios, mac]) {
        for (final f in flags) {
          expect(dist(f, p).secretUnlock, p == android && f == 'rustore', reason: '$p × «$f»');
        }
      }
    });

    test('Android: RuStore при любом флаге — оценка, страница, Шумок, Нарды', () {
      for (final f in flags) {
        final d = dist(f, android);
        expect(d.store, Store.rustore);
        expect(d.review, ReviewMethod.rustore);
        expect(d.storePageUrl, 'https://www.rustore.ru/catalog/app/ru.nightdevcraft.chess');
        expect(d.rateUrl, d.storePageUrl);
        expect(d.shumokUrl, kShumokUrl);
        expect(d.nardyUrl, kNardyUrl);
        expect(d.packsFree, isFalse);
      }
    });

    test('Apple: системное окно оценки; без appStoreId нет ни «Оценить», ни ссылки', () {
      for (final p in [ios, mac]) {
        for (final f in flags) {
          final d = dist(f, p);
          expect(d.store, Store.appStore);
          expect(d.review, ReviewMethod.storeKit);
          expect(d.rateUrl, isEmpty);
          expect(d.storePageUrl, isEmpty);
          expect(d.shumokUrl, isEmpty);
          expect(d.nardyUrl, isEmpty, reason: 'кросс-промо Нард скрыто, пока нет ссылки App Store');
        }
      }
    });

    test('Apple с appStoreId: «Оценить» и ссылка на страницу', () {
      for (final p in [ios, mac]) {
        final d = dist('appstore', p, appStoreId: '123456');
        expect(d.storePageUrl, 'https://apps.apple.com/app/id123456');
        expect(d.rateUrl, 'https://apps.apple.com/app/id123456?action=write-review');
      }
    });

    test('кросс-промо: дистрибутив × платформа — в сборках Apple выключено константой, даже со ссылками', () {
      expect(kAppleCrossPromo, isFalse, reason: 'первый выпуск в App Store — без ссылок на наши приложения');
      for (final p in [android, ios, mac]) {
        for (final f in flags) {
          final d = dist(f, p, appStoreId: '123456', shumok: 'https://apps.apple.com/app/id42', nardy: 'https://apps.apple.com/app/id7');
          final config = AppConfig(
            appName: 'Шахматы',
            packageName: 'ru.nightdevcraft.chess',
            version: '1.0.0',
            channelPrefix: 'chess',
            privacyPolicyUrl: '',
            distribution: d,
          );
          final onAndroid = p == android;
          expect(d.nardyUrl, onAndroid ? kNardyUrl : isEmpty, reason: '$p × «$f»: Нарды');
          expect(d.shumokUrl, onAndroid ? kShumokUrl : isEmpty, reason: '$p × «$f»: Шумок');
          for (final place in NardyPromoPlace.values) {
            expect(nardyPromoAt(config, place), onAndroid, reason: '$p × «$f»: Нарды, $place');
          }
        }
      }
    });

    test('macOS бесплатна при любом флаге', () {
      for (final f in flags) {
        final d = dist(f, mac);
        expect(d.id, 'mac');
        expect(d.ads || d.metrica || d.trackingPrompt || d.secretUnlock, isFalse);
        expect(d.packsFree, isTrue, reason: 'наборы на Mac открыты без ролика');
      }
    });

    test('наборы бесплатны только на macOS', () {
      for (final p in [android, ios]) {
        for (final f in flags) {
          expect(dist(f, p).packsFree, isFalse, reason: '$p × «$f»');
        }
      }
    });
  });

  group('проверка релизной сборки: платформа × флаг × ключи', () {
    AppConfig config(
      Distribution d, {
      String unit = 'R-M-1-2',
      String metrica = 'key',
      bool allowDemo = false,
    }) =>
        AppConfig(
          appName: 'Шахматы',
          packageName: 'ru.nightdevcraft.chess',
          version: kAppVersion,
          channelPrefix: 'chess',
          privacyPolicyUrl: 'https://example.com',
          distribution: d,
          allowDemo: allowDemo,
          adUnits: AdUnits(rewarded: unit, interstitial: unit, banner: unit),
          metricaApiKey: metrica,
        );

    const android = TargetPlatform.android;
    const ios = TargetPlatform.iOS;

    test('свой флаг и все ключи — сборку можно выпускать', () {
      expect(releaseConfigProblem(config(dist('rustore', android)), platform: android), isNull);
      expect(releaseConfigProblem(config(dist('appstore', ios)), platform: ios), isNull);
    });

    test('флаг чужой платформы или опечатка — проблема', () {
      for (final (f, p) in [('appstore', android), ('rustore', ios), ('default', android), ('default', ios), ('AppStore', ios)]) {
        final problem = releaseConfigProblem(config(dist(f, p)), platform: p);
        expect(problem, isNotNull, reason: '$p × «$f»');
        expect(problem, contains(p == ios ? 'appstore.local.json' : 'rustore.local.json'));
      }
    });

    test('демо-блок или пустой блок — проблема', () {
      for (final (f, p) in [('rustore', android), ('appstore', ios)]) {
        expect(releaseConfigProblem(config(dist(f, p), unit: DemoAdUnits.rewarded), platform: p), isNotNull);
        expect(releaseConfigProblem(config(dist(f, p), unit: ''), platform: p), isNotNull);
      }
    });

    test('без ключа метрики — проблема', () {
      for (final (f, p) in [('rustore', android), ('appstore', ios)]) {
        expect(releaseConfigProblem(config(dist(f, p), metrica: ''), platform: p), isNotNull);
      }
    });

    test('CHESS_ALLOW_DEMO на iOS снимает проверку ключей, но не флага', () {
      expect(
        releaseConfigProblem(config(dist('appstore', ios), unit: DemoAdUnits.rewarded, metrica: '', allowDemo: true), platform: ios),
        isNull,
      );
      expect(releaseConfigProblem(config(dist('default', ios), allowDemo: true), platform: ios), isNotNull);
    });

    test('CHESS_ALLOW_DEMO на Android ничего не снимает: проверка как до App Store', () {
      final d = dist('rustore', android);
      expect(releaseConfigProblem(config(d, unit: DemoAdUnits.rewarded, allowDemo: true), platform: android), isNotNull);
      expect(releaseConfigProblem(config(d, unit: '', allowDemo: true), platform: android), isNotNull);
      expect(releaseConfigProblem(config(d, metrica: '', allowDemo: true), platform: android), isNotNull);
      expect(releaseConfigProblem(config(d, allowDemo: true), platform: android), isNull);
    });

    test('заголовок экрана с причиной — по магазину платформы', () {
      expect(releaseProblemTitle(android), 'Сборка собрана без ключей RuStore.');
      expect(releaseProblemTitle(ios), 'Сборка собрана без ключей App Store.');
    });
  });

  group('buildAppConfig', () {
    tearDown(() => debugDevToolsOverride = null);

    test('без флага (как в тестах) — ни рекламы, ни метрики ни на одной платформе', () {
      debugDevToolsOverride = false;
      for (final p in TargetPlatform.values) {
        final c = buildAppConfig(platform: p);
        expect(c.distribution.ads, isFalse, reason: '$p');
        expect(c.metricaApiKey, isEmpty, reason: '$p');
      }
    });

    test('дев-сборка: демо-ролики на телефоне, на Mac рекламы нет', () {
      debugDevToolsOverride = true;
      for (final p in TargetPlatform.values) {
        final c = buildAppConfig(platform: p);
        final phone = p == TargetPlatform.android || p == TargetPlatform.iOS;
        expect(c.adsEnabled, phone, reason: '$p');
        expect(c.rewardedOnly, isTrue, reason: '$p');
        expect(c.adUnits.rewarded, DemoAdUnits.rewarded);
      }
    });

    test('без флага в релизе — рекламы нет', () {
      debugDevToolsOverride = false;
      for (final p in TargetPlatform.values) {
        expect(buildAppConfig(platform: p).adsEnabled, isFalse, reason: '$p');
      }
    });

    test('удалённый конфиг: пустой define — боевой адрес', () {
      for (final p in TargetPlatform.values) {
        expect(buildAppConfig(platform: p).remoteConfigUrl, isNotEmpty, reason: '$p');
      }
      expect(remoteConfigUrlFor(define: ''), kRemoteConfigUrl);
      expect(remoteConfigUrlFor(define: '  '), kRemoteConfigUrl);
      expect(remoteConfigUrlFor(define: ' https://example.com/c.json '), 'https://example.com/c.json');
      expect(kRemoteConfigUrl, 'https://nightdevcraft.ru/chess/config.json');
    });

    test('номер сборки и Apple ID доходят до конфига', () {
      final c = buildAppConfig(platform: TargetPlatform.android);
      expect(c.build, kAppBuild);
      expect(c.appStoreId, kAppStoreId);
      final apple = buildAppConfig(platform: TargetPlatform.iOS);
      expect(apple.distribution.storePageUrl, 'https://apps.apple.com/app/id6831266823');
      expect(apple.distribution.rateUrl, 'https://apps.apple.com/app/id6831266823?action=write-review');
    });

    test('macOS: ключ метрики не попадает в конфиг', () {
      debugDevToolsOverride = false;
      expect(buildAppConfig(platform: TargetPlatform.macOS).metricaApiKey, isEmpty);
    });

    test('CHESS_ALLOW_DEMO доходит до конфига только на iOS: пометки «Демо-ключи» нет на Android и macOS', () {
      for (final p in TargetPlatform.values) {
        expect(buildAppConfig(platform: p, allowDemo: true).allowDemo, p == TargetPlatform.iOS, reason: '$p');
      }
    });
  });
}
