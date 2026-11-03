# Виток 1. Тулчейн, зависимости, adaptive_nav, инвентаризация

## Инвентаризация (до правок)

### Версии
| Что | Версия |
|---|---|
| Flutter | 3.47.1 (stable, 2026-08-19), Dart 3.13.1 |
| Xcode | 27.2 (27B52) — финальный, не бета; SDK iOS ≥ 27.1 есть |
| JDK | системной Java нет; Gradle собирает встроенной JDK Android Studio — OpenJDK 25.0.3 |
| Gradle | было 9.3.1 → стало 9.8.2 |
| AGP | было 9.1.0 → стало 9.5.0 |
| Kotlin | было 2.4.0 → стало 2.4.21; `android.builtInKotlin` было `false` → `true` |
| Минимальная iOS | 15.0 (как ставит Flutter), macOS 12.0 |

### Что завязано на RuStore/Android
- **Реклама**: `yandex_mobileads` 8.6.0 — уже на новом API (`YandexAds`, `AdRequest(adUnitId:)`, `loadAd` → `Future<Ad>`); переход через 8.0 сделан раньше, поэтому теста на рекламу в этом витке нет (по `RUNNER.md` — только если пакет обновлялся). Закрытие межстраничной ждётся без таймаута по часам (`_awaitClose`), награда, пришедшая до сбоя, не теряется.
- **ATT** уже был: пакет `app_tracking_transparency`, запрос внутри `YandexAdService._ensureInit` (перед инициализацией SDK, т.е. и перед загрузкой межстраничной в начале партии — раньше показа). В витке 2 заменяется своим Swift-каналом и запросом ровно перед показом.
- **AppMetrica**: `appmetrica_plugin` 4.1.0, поднимается на Android и iOS при непустом ключе.
- **Оценка**: `flutter_rustore_review` в проекте **не было**. После победы показывалось своё окно «Нравится игра?» (Оценить / Позже / Не спрашивать) → открывалась страница RuStore (или App Store при заданном `CHESS_APPSTORE_ID`). Пункт «Оценить» в настройках — та же ссылка.
- **Ссылки на магазин**: `AppConfig.storeName / storePageUrl / rateUrl` — RuStore, либо App Store, если задан `CHESS_APPSTORE_ID` и платформа iOS/macOS.
- **Кросс-промо**: «Нарды» (`lib/features/promo/cross_promo.dart`) — только Android, в настройках и под стикером «Мат!»; «Шумок» под стикером «Спать пора» — Android → RuStore, iOS/macOS → `kShumokAppStoreUrl` (пусто → скрыто).
- **Обновления**: своего механизма обновлений (RuStore Update SDK) нет.
- **Удалённый конфиг**: `CHESS_REMOTE_CONFIG_URL` → `https://nightdevcraft.ru/chess/config.json`, исходник — `docs/config/config.json`.
- Свой канал `chess/links` (открыть адрес) есть на Android (`MainActivity.kt`) и на iOS (`AppDelegate.swift`); на macOS его нет — ссылки на Mac не открываются (чинится в витке 2/3).

### Stockfish (только описание, не трогал)
`stockfish_chess_engine` 0.8.2 — FFI-плагин (`ffiPlugin: true` на android/ios/macos), нативный код собирается из исходников плагина через CocoaPods (`stockfish_chess_engine` в `ios/Podfile.lock` и `macos/Podfile.lock`). Обвязка — `lib/features/game/engine_service.dart` (`UciChannel` поверх `Stockfish()` плагина).

### Секрет, окно оценки, мёртвая реклама
- **Секрет «разблокировка всего»** есть: 10 нажатий в настройках (`settings_screen.dart`, разрешается удалённым `secretTaps`), флаг `core.unlockAll`; выключает рекламу целиком. В Apple-сборках вырезается в витке 2.
- **Окно «Нравится игра?»** было (`lib/features/game/rate_prompt.dart`) — убрано везде (решение в `00-decisions.md`).
- **Реклама при открытии (app-open)** — мёртвая: `AdsCoordinator.onColdStart` нигде не вызывался, при этом были `showAppOpen` в сервисе, `AppOpenRules`, `shouldShowAppOpen`, раздел `appOpen` удалённого конфига, демо-блок и `CHESS_AD_APP_OPEN`. Удалено.
- Бриф (`docs/BRIEF.md`) ничего мёртвого не описывает: app-open в нём нет, «реклама Яндекса», «наборы за ролик», «подсказки за ролик» — живые.

### `ios/` и `macos/`
- Обе папки есть. Иконки — не стандартные Flutter: персонаж-пешка с короной (iOS 1024 без альфы; macOS — со скруглением). Менять не нужно.
- iOS `Info.plist`: уже есть `ITSAppUsesNonExemptEncryption=false`, `NSUserTrackingUsageDescription` (только по-русски), `SKAdNetworkItems` (227 шт.); `CFBundleDisplayName` = «Chess» без локализаций; перевёрнутого портрета на iPhone нет.
- iOS: bundle id `ru.nightdevcraft.chess` (как Android `applicationId`), `DEVELOPMENT_TEAM = 58F7JEH7HS` у Runner.
- macOS: bundle id тот же, `PRODUCT_NAME = chess`, песочница с `network.client` (Release) и `network.client` + `network.server` + JIT (Debug); меню — шаблон Flutter.

### iOS: SPM или CocoaPods
Только **CocoaPods**: в `pubspec.yaml` проекта `flutter: config: enable-swift-package-manager: false` (SDK РСЯ есть только в CocoaPods и тянет AppMetrica + KSCrash). Так и оставлено — смеси нет, `-ObjC` ставит CocoaPods.

## Что сделано
- **Android**: Gradle 9.8.2, AGP 9.5.0, Kotlin 2.4.21, `android.builtInKotlin=true`; плагин `kotlin-android` в app и раньше не применялся — обновлён комментарий. `android.newDsl=false` оставлен. JDK не менялась.
- **adaptive_nav** 0.13.0 → 0.15.1, добавлен `adaptive_nav_ios` 0.1.1 (подключается к раскладкам в витке 4).
  - `chromeLayout` принимает третий аргумент `SystemGeometry?`.
  - `reselect: BranchReselect.none` — повторное нажатие на текущий раздел панели ничего не делает, как было в RuStore-версии (и как в Нардах). Партия закрывает панель (`showsChrome` для `GameRoute` — `false`), так что сбросить её повторным тапом и раньше было нельзя.
  - Старых обходов «назад» (`setFrameworkHandlesBack`, свой `onNavigationNotification`) в проекте не было.
- **Мёртвый код app-open** удалён: `AdService.showAppOpen`, `kAppOpenTimeout`, `AdsCoordinator.onColdStart`, `AppOpenRules`, `shouldShowAppOpen`, `RemoteConfig.appOpen`, `DemoAdUnits.appOpen`/`AdUnits.appOpen`, `AppEnv.adAppOpen`. Из тестов `interstitial_policy_test`, `remote_config_test`, `app_env_test` убраны проверки app-open. В образцах `.vscode/defines/*.example.json` убран `CHESS_AD_APP_OPEN` (в `*.local.json` ключ остался — он просто не читается).
- **Окно «Нравится игра?»** убрано: `askRate` сразу просит форму магазина (`lib/core/rate/store_review.dart`, как в Нардах): Android — форма RuStore из `flutter_rustore_review` 10.5.4, при ошибке — страница игры в RuStore; остальные платформы пока — страница магазина (системное окно Apple — виток 2). Политика частоты та же: не раньше 3 побед и 2 дней после установки, после показа — не раньше чем через 30 дней (`RatePromptPolicy.onShown`); кто раньше ответил «Оценил»/«Не спрашивать», тех больше не просим. Строки `gameRate*` удалены из ARB. Дев-пункт — «DEV: форма оценки».

## Решения по сомнениям
- **`flutter_rustore_review` в проекте не было**, а решение «убрать окно везде» оставило бы Android без просьбы об оценке (или с автоматическим переходом на страницу магазина, что хуже). Выбрано, как в Нардах: форма RuStore SDK сразу после победы, запасной путь — страница. Сборка на AGP 9.5 проходит; Flutter предупреждает, что плагин применяет Kotlin Gradle Plugin сам (в будущих версиях сломается — как и в Нардах).
- `reselect` — `none`, как в Нардах и как вело себя приложение до обновления.

## Проверка
- `flutter analyze` — без замечаний.
- `flutter build apk --release` — собрано (84.1 MB). Предупреждение Flutter: `flutter_rustore_review` сам применяет Kotlin Gradle Plugin (в будущих версиях Flutter сломается — как в Нардах).
- `flutter build ios --release --no-codesign` — собрано; `duplicate symbol` в логе нет.
- `flutter build macos --release` — собрано (`chess.app`).
- Тесты (только изменённые файлы): `test/core/interstitial_policy_test.dart`, `test/core/remote_config_test.dart`, `test/app_env_test.dart` — 20 из 20.
- Движок, ИИ и их тесты не запускались.

## Блокеры для Андрея
- Нет.

## Что посмотреть Андрею
- **Android, «назад»** (в т. ч. predictive back): из разделов возвращается в главное меню; из партии — диалог выхода, как раньше.
- **Планшет/широкое окно**: повторный тап по текущему разделу в боковой панели ничего не делает (урок/задача остаются открытыми).
- **Межстраничная** между партиями и **ролик** (открытие набора, подсказка) — показ и награда, как раньше.
- **После третьей победы** (через 2 дня после установки) вместо окна «Нравится игра?» сразу форма RuStore; без RuStore — страница игры. Дев-пункт «DEV: форма оценки» в настройках дев-сборки.
- `android/gradle.properties`, `android/settings.gradle.kts`, `android/gradle/wrapper/gradle-wrapper.properties`, `android/app/build.gradle.kts` — версии.
