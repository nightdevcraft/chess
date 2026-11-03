# Виток 2. Дистрибутивы и iOS по правилам App Store

## Что сделано

### Distribution (`lib/core/config/distribution.dart`)
Один объект решает всё, чем сборки отличаются, — как в Нардах:

| Платформа | `CHESS_DIST` | Реклама / метрика | ATT | Оценка | «Оценить», страница | Нарды / Шумок | Секрет | Наборы |
|---|---|---|---|---|---|---|---|---|
| Android | `rustore` | да | — | форма RuStore → страница | RuStore | RuStore | да | за ролики |
| Android | другое | нет | — | форма RuStore → страница | RuStore | RuStore | нет | за ролики |
| iOS | `appstore` | да | да | системное окно | App Store, пока `kAppStoreId` пуст — скрыто | App Store, пока ссылки пусты — скрыто | нет | за ролики |
| iOS | другое | нет | нет | системное окно | так же | так же | нет | за ролики |
| macOS | любой | нет | нет | системное окно | так же | так же | нет | бесплатно |

- `AppConfig` получил `distribution` и `allowDemo`; `storeName`, `storePageUrl`, `rateUrl` берутся из него. `CHESS_APPSTORE_ID` больше не читается — вместо него константы `kAppStoreId` и `kNardyAppStoreUrl` в `lib/app/env.dart` (как в Нардах); Шумок — `kShumokAppStoreUrl` в `styles_catalog.dart`, как было.
- Разбросанные проверки платформы заменены: кросс-промо Нард (`nardyPromoAt(config, …)`), Шумок под стикером, бесплатные наборы на Mac (`Distribution.packsFree` вместо `packsFree` по платформе), метрика (ключ пуст везде, где `metrica = false`), реклама (`YandexAdService` создаётся только там, где реклама включена). Проверка платформы осталась только в `orientation_policy.dart` (телефон или окно десктопа — это не дистрибутив) и в ожидании закрытия рекламы (Android/iOS ведут себя по-разному).
- Дев-сборки (debug/profile/`CHESS_DEV`) на телефоне, как и раньше, показывают демо-ролики за награду (наборы надо проверять без боевых ключей); на Mac — нет.
- Новые строки только там, где на Apple нельзя писать «в RuStore»: `stickersNardyOpenAppStore` («Нарды в App Store»), `settingsNardyHintAppStore`, и пометка `settingsDemoKeys` («Демо-ключи»). Пока ссылки на Нарды в App Store нет, эти строки не видны.

### Релизная проверка и демо-ключи
- `releaseConfigProblem(config, platform:)`: Android и iOS проверяются по своему флагу; iOS без `appstore`, с демо-блоком или без ключа метрики → экран «Сборка собрана без ключей App Store.» с причиной. Требование `CHESS_APPSTORE_ID` снято (как в Нардах: пока id нет, «Оценить» скрыт).
- `CHESS_ALLOW_DEMO=true` действует только на iOS: снимает проверку ключей (не флага); в настройках — строка «Демо-ключи». На Android проверка прежняя.
- Секрет «для своих»: `AppEnv.secretUnlockBuild = CHESS_DIST == 'rustore'` (константа) + `Distribution.secretUnlock`; в Apple-сборках вместо жеста — обычная строка версии, код жеста вырезается. В RuStore — как было (по-прежнему разрешается удалённым `secretTaps`).

### Свой Swift-канал (iOS и macOS)
- `ios/Runner/ChessApple.swift`: `chess/links` (открыть адрес), `chess/apple` — `trackingStatus`, `requestTracking` (ATT), `requestReview` (`AppStore.requestReview` / `SKStoreReviewController`). `AppDelegate.swift` регистрирует его и ставит аудиосессию `.ambient`; `just_audio` на iOS сессией не управляет (`handleAudioSessionActivation: false`).
- `macos/Runner/ChessApple.swift`: ссылки через `NSWorkspace`, окно оценки, ATT — «не требуется», канал команд меню (Dart-сторона — в витке 3). Ссылки на Mac работали и раньше (свой канал в `MainFlutterWindow.swift`) — перенесены сюда.
- Dart: `lib/core/platform/apple_services.dart` (`AppleServices`, `TrackingConsent`), `lib/core/rate/store_review.dart` — способ `storeKit`.
- **ATT**: пакет `app_tracking_transparency` убран. Раньше вопрос задавался при инициализации SDK (то есть при первой загрузке межстраничной в начале партии); теперь `AdsCoordinator` спрашивает ровно перед первым показом — ролика по нажатию или первой межстраничной. Ответ ни на что не влияет: реклама и награда — при любом.
- «Оценить» в настройках на Apple → `https://apps.apple.com/app/id<ID>?action=write-review`; `kAppStoreId` пуст → пункта нет. После победы — системное окно оценки по той же политике, что форма RuStore на Android.
- Ссылки проверены по коду: политика, исходники, почта, Нарды, Шумок, паки стикеров — всё через `chess/links`, который есть на всех трёх платформах.

### Info.plist, приватность, оформление
- `CFBundleLocalizations` = en, ru; `ITSAppUsesNonExemptEncryption = false` (было); `UIBackgroundModes` нет.
- `ios/Runner/{en,ru}.lproj/InfoPlist.strings`: `CFBundleDisplayName`/`CFBundleName` — Chess / Шахматы (как `app_name` на Android), `NSUserTrackingUsageDescription` — текст из Нард. Базовые значения в `Info.plist` — английские.
- `SKAdNetworkItems`: `tool/update_skadnetwork.sh` (из Нард) запущен — в списке Яндекса 228, дописано 2, всего 229.
- `ios/Runner/PrivacyInfo.xcprivacy`: `NSPrivacyTracking = true`, данные по разделу 9 плейбука (ID устройства, взаимодействие, рекламные данные, приблизительное местоположение, сбои, прочая диагностика), домены трекинга не дублируются (их объявляет AppMetricaAdSupport). API с обязательной причиной: проверены наш код и плагины без своих манифестов (adaptive_nav_ios, appmetrica_plugin, audio_session, just_audio, yandex_mobileads, stockfish_chess_engine). Единственный — `fstat()` в Stockfish (`syzygy/tbprobe.cpp`, размер файла таблиц) → `NSPrivacyAccessedAPICategoryFileTimestamp`, причина `C617.1`.
- Иконка iOS — не стандартная Flutter (пешка с короной, без альфы) — не менялась.
- Экран запуска — `#252B49`, как заставка Android (`splash_bg`, «синий из иконки»), а не фон темы `#0D1224`. Оставлено как в RuStore.
- `DEVELOPMENT_TEAM = 58F7JEH7HS` у всех конфигураций iOS (у Runner уже был; добавлен RunnerTests).
- Ориентации в `Info.plist`: на iPhone добавлен перевёрнутый портрет (для Duo); обычный iPhone, как и прежде, закрепляет портрет кодом по размеру окна (`orientation_policy.dart`).
- Bundle ID — `ru.nightdevcraft.chess`, как Android `applicationId` (формат Apple подходит), на iOS и macOS один.
- Новые файлы добавлены в проекты Xcode (`project.pbxproj`, регионы en/ru).

### Ключи и скрипт сборки
- `tool/build_release.sh <rustore|appstore|mac> [--allow-demo|--no-sign]` — из Нард: ключи из `.vscode/defines/<цель>.local.json` через `plutil`, отказ на демо-ключах, проверка сертификатов, для `appstore` — `flutter build ios --config-only` и проверка `CHESS_DIST=appstore` в `ios/Flutter/Generated.xcconfig`.
- `.vscode/defines/appstore.example.json` без `CHESS_APPSTORE_ID` (в `appstore.local.json` ключ остался — он не читается). `.vscode/` вне git.

## Тесты
- `test/app_env_test.dart` переписан: матрица «платформа × флаг» (реклама, метрика, ATT, секрет, оценка, ссылки, Нарды/Шумок, бесплатные наборы), проверка релиза × ключи × `CHESS_ALLOW_DEMO`, `buildAppConfig` (дев-ролики только на телефоне).
- `test/settings/secret_unlock_test.dart` (файл Андрея): включён жест через `debugSecretUnlockOverride = true` — без этого в тестах (сборка без `CHESS_DIST`) жеста нет.
- `test/golden/harness.dart`: эталоны снимаются как сборка RuStore на Android (`Distribution.resolve(rustore, android)`), иначе «Оценить», Нарды и Шумок пропали бы с существующих эталонов настроек и стикеров.

## Проверка
- `flutter analyze` — без замечаний.
- `tool/build_release.sh appstore --allow-demo --no-sign` — собрано (`Runner.app`, 54.3 MB); `Generated.xcconfig` с `CHESS_DIST=appstore`; в бандле `PrivacyInfo.xcprivacy`, `en.lproj`/`ru.lproj`.
- `tool/build_release.sh rustore` — AAB собран (92.7 MB), подписан ключом из `android/key.properties`. В releases/ не складывал.
- Отказ без `--allow-demo` на демо-ключах проверен один раз на копии скрипта с `appstore.example.json` вместо ключей (боевые iOS-ключи в `appstore.local.json` уже есть): «Сборка для appstore не собрана: ключи не боевые» + список и подсказка про `--allow-demo`, код 1.
- Тесты: `test/app_env_test.dart`, `test/settings/secret_unlock_test.dart` — 26 из 26.

## Решения по сомнениям
- Требование `CHESS_APPSTORE_ID` в релизной проверке снято: по решению «пока ссылка пуста — пункт скрыт», и Нарды так же.
- Текст ATT — из Нард (по заданию), прежний текст из `Info.plist` заменён.
- Экран запуска оставлен синим `#252B49` — как на Android (правило «как в RuStore» важнее «цвет фона темы»).

## Блокеры для Андрея
- Нет.

## Что посмотреть Андрею
- **iOS-симулятор, сборка `tool/build_release.sh appstore --allow-demo --no-sign`** (или `flutter run --dart-define=CHESS_DIST=appstore --dart-define=CHESS_ALLOW_DEMO=true`): окно ATT появляется только при первом нажатии «смотреть ролик» в наборе (Коллекция → Наборы) или перед первой межстраничной; при отказе ролик показывается и набор продвигается.
- **Настройки на iOS**: внизу строка «Демо-ключи»; пунктов «Оценить» и «Нарды» нет; 10 нажатий по версии ничего не делают.
- **Стикеры** «Мат!» и «Спать пора» на iOS — без карточек Нард и Шумка.
- **Иконка и экран запуска** — как раньше (синий фон).
- **Музыка из другого приложения** не останавливается звуками игры.
- **Android**: настройки, «Оценить в RuStore», Нарды, секрет — как было.
