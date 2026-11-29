import 'package:chess/core/config/distribution.dart';
import 'package:chess/core/platform/store_links.dart';
import 'package:chess/core/remote_config/app_update.dart';
import 'package:chess/core/remote_config/remote_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const pkg = 'ru.nightdevcraft.chess';

  group('секция update (формат Шумка)', () {
    PlatformUpdate? info(String json, [TargetPlatform p = TargetPlatform.android]) =>
        RemoteConfig.tryParse(json)?.update.forPlatform(p);
    UpdateStatus? status(String json, int build, [TargetPlatform p = TargetPlatform.android]) =>
        UpdateStatus.evaluate(info: info(json, p), build: build);

    const doc = '''
{
  "schema": 1,
  "update": {
    "android": {
      "latest_version": "1.0.10",
      "latest_build": 12,
      "min_build": 5,
      "default_store": "rustore",
      "store": {"rustore": {"url": "https://example.com/rustore"}, "googleplay": {"url": ""}},
      "notes": {"ru": "Новые ивенты", "en": " ", "de": 5},
      "future_field": [1, 2]
    },
    "ios": {
      "latest_version": "1.0.10",
      "latest_build": 12,
      "store": {"appstore": {"app_id": "123", "url": ""}},
      "notes": {"ru": "", "en": ""}
    }
  }
}''';

    test('сборка меньше latest_build — плашка; равна или больше — нет', () {
      final s = status(doc, 11)!;
      expect(s.urgency, UpdateUrgency.available);
      expect(s.info.latestVersion, '1.0.10');
      expect(s.info.latestBuild, 12);
      expect(status(doc, 12), isNull);
      expect(status(doc, 13), isNull);
      // Сборка неизвестна — плашки нет.
      expect(status(doc, 0), isNull);
    });

    test('сборка меньше min_build — «устарела», без крестика', () {
      expect(status(doc, 4)!.urgency, UpdateUrgency.required);
      expect(status(doc, 5)!.urgency, UpdateUrgency.available);
      // min_build выше latest_build — всё равно «устарела».
      expect(status('{"update": {"android": {"latest_build": 3, "min_build": 9}}}', 5)!.required, isTrue);
    });

    test('notes: свой язык, потом en, потом ru; пусто — стандартный текст', () {
      final a = info(doc)!;
      expect(a.notes, {'ru': 'Новые ивенты'});
      expect(a.notesFor('ru'), 'Новые ивенты');
      expect(a.notesFor('en'), 'Новые ивенты');
      expect(info(doc, TargetPlatform.iOS)!.notesFor('ru'), isEmpty);
      expect(info('{"update": {"android": {"notes": "x"}}}')!.notesFor('ru'), isEmpty);
    });

    test('ссылки: url из конфига, пустой — запасная', () {
      List<String> android(String json, {String? installer, Store build = Store.rustore}) =>
          updateStoreUrls(info(json)!, package: pkg, appStoreId: '', platform: TargetPlatform.android,
              installer: installer, build: build);
      const rustore = ['https://www.rustore.ru/catalog/app/$pkg'];

      expect(android(doc), ['https://example.com/rustore']);
      expect(android('{"update": {"android": {"store": {"rustore": {"url": ""}}}}}'), rustore);
      // Google Play без ссылки — приложения там нет, ведём в RuStore (как Шумок).
      expect(android(doc, installer: kGooglePlayInstaller), ['https://example.com/rustore']);
      const play = '{"update": {"android": {"default_store": "googleplay", '
          '"store": {"googleplay": {"url": "https://example.com/play"}}}}}';
      expect(android(play, installer: kGooglePlayInstaller), ['market://details?id=$pkg', 'https://example.com/play']);
      // Установщик неизвестен — default_store, без него — по сборке.
      expect(android(play), ['market://details?id=$pkg', 'https://example.com/play']);
      expect(android(play, installer: kRuStoreInstaller), rustore);
      expect(
        android('{"update": {"android": {"store": {"googleplay": {"url": "https://example.com/play"}}}}}',
            build: Store.googlePlay),
        ['market://details?id=$pkg', 'https://example.com/play'],
      );

      String ios(String json, {String appStoreId = ''}) => appStoreUrlFor(info(json, TargetPlatform.iOS), appStoreId);
      expect(ios('{"update": {"ios": {"store": {"appstore": {"app_id": "1", "url": "https://example.com/as"}}}}}'),
          'https://example.com/as');
      expect(ios(doc), 'https://apps.apple.com/app/id123');
      expect(ios('{"update": {"ios": {}}}', appStoreId: '777'), 'https://apps.apple.com/app/id777');
      expect(ios('{"update": {"ios": {}}}'), isEmpty);
    });

    test('мусор и macOS — плашки нет, ничего не падает', () {
      expect(info(doc, TargetPlatform.macOS), isNull);
      for (final json in [
        '{}',
        '{"update": null}',
        '{"update": []}',
        '{"update": {"ios": {"latest_build": 99}}}',
        '{"update": {"android": "9"}}',
        '{"update": {"android": {"latest_build": "99"}}}',
        '{"update": {"android": {"latest_build": 9.5}}}',
        '{"update": {"android": {"latest_version": "9.9.9", "store": [], "notes": []}}}',
        '{"update": {"android": {"version": "9.9.9", "message": {"ru": "x"}}}}',
      ]) {
        expect(status(json, 1), isNull, reason: json);
      }
      expect(status('{"update": {"android": {"latest_build": 9.0}}}', 1)!.info.latestBuild, 9);
    });

    test('schema: 1 или старое version: 1; чужая — конфиг целиком мимо', () {
      expect(RemoteConfig.tryParse('{"version": 1, "ads": {"banner": false}}')!.bannerEnabled, isFalse);
      expect(RemoteConfig.tryParse('{"schema": 1}'), isNotNull);
      expect(RemoteConfig.tryParse('{"schema": 2, "update": {"android": {"latest_build": 99}}}'), isNull);
    });
  });
}
