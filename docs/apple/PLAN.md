# План выпуска в App Store и Mac App Store

Файл только дописывается. Отчёты — `iterN.md`.

## Виток 1. Тулчейн, зависимости, adaptive_nav, инвентаризация
- Инвентаризация: версии, всё, что завязано на RuStore/Android, Stockfish, секрет, окно оценки, мёртвая реклама, `ios/`/`macos/`, SPM/CocoaPods.
- Android: Gradle 9.8.2, AGP 9.5.0, Kotlin 2.4.21, `android.builtInKotlin=true`, без `kotlin-android` в app.
- iOS: остаётся CocoaPods (SPM выключен в `pubspec.yaml` проекта, Stockfish — FFI-плагин на CocoaPods).
- `yandex_mobileads` уже 8.6.0 — переход через 8.0 сделан раньше; тест на рекламу не нужен.
- `adaptive_nav` 0.13 → 0.15.1 + `adaptive_nav_ios`; `chromeLayout` с `SystemGeometry?`, `reselect: none` (как было).
- Мёртвый код: реклама при открытии (app-open). Окно «Нравится игра?» — убрать везде; оценка — форма RuStore (как в Нардах), запасной путь — страница магазина.
- Проверка: `flutter analyze`, сборки apk / ios --no-codesign / macos.

## Виток 2. Дистрибутивы и iOS по правилам App Store
- `Distribution` (как в Нардах): реклама, метрика, ATT, оценка, ссылки, кросс-промо Нард/Шумка, секрет, бесплатные наборы на Mac. `CHESS_DIST`: `rustore` — только Android, `appstore` — только iOS; macOS бесплатна.
- `CHESS_ALLOW_DEMO` (только iOS) + пометка «Демо-ключи»; экран с причиной для релиза без ключей; `kAppStoreId`/`kNardyAppStoreUrl` в `env.dart`.
- Свой Swift-канал `chess/apple` + `chess/links` на iOS и macOS: ATT, окно оценки, ссылки; пакет `app_tracking_transparency` убрать. ATT — перед первым показом.
- Info.plist: локализации, ориентации с перевёрнутым портретом, `InfoPlist.strings` ru/en, `PrivacyInfo.xcprivacy`, SKAdNetwork по списку Яндекса (`tool/update_skadnetwork.sh`), ambient-аудиосессия, экран запуска.
- `tool/build_release.sh <rustore|appstore|mac> [--allow-demo|--no-sign]`.
- Тест: матрица флаг × платформа (`test/app_env_test.dart`).

## Виток 3. macOS и выпуск без деплоя
- `macos/` уже есть, Stockfish собирается. Песочница: в Release только `network.client` (удалённый конфиг).
- `PRODUCT_NAME = Chess`, имя «Шахматы»/«Chess» через `InfoPlist.strings` + `LSHasLocalizedDisplayName`; меню из Нард (ru `MainMenu.strings`, «Настройки…» ⌘, → раздел настроек), без вкладок окна.
- На Mac скрыть «Анонимную статистику» и «Вибрацию»; `PrivacyInfo.xcprivacy` без сбора данных; минимальный размер окна — по эталонам `test/golden/apple_test.dart`.
- `ExportOptions.plist` iOS/macOS, `tool/archive_release.sh`, задачи «📦» в `.vscode/tasks.json`.
- `docs/apple/store/`: тексты ru/en для iOS и Mac, `tool/check_store_texts.dart`, анкета приватности, возрастной рейтинг, заметки для ревью, `PUBLISHING.md`. Политика — дописать `docs/privacy/index.html`.

## Виток 4. iPhone Duo
- `DuoGeometryProvider` (adaptive_nav_ios) вокруг приложения; `DuoFrame` из Нард: определение Duo, `DuoLayout`, приложение под глобальным ключом, обёртки страниц одинаковые во всех позах (`DuoPage`), «наверх» по строке статуса.
- Кнопки шапок через `PaneToolbar`: корни разделов — `ScreenToolbar`, меню — шестерёнка, партия — «В меню» и меню партии; `liftHeadersIntoStatusRow` на внутреннем в портрете.
- Ориентации на Duo не закреплять (`orientation_policy.dart` из Нард).
- Партия на внешнем экране: в альбоме — доска во всю ширину со строкой под ней (`preferWide`), отступы сверху и снизу поровну.
- Низкие окна: открыть все листы и диалоги во всех позах; переполнение — исправить.
- Тесты: `test/app/layout_state_test.dart` (сохранение партии), эталоны `test/golden/duo_test.dart`.

## Виток 5. Скриншоты
- Исходников слайдов RuStore нет (только JPG): подписи переписать с JPG, оформление повторить, сцены — те же, что в `store_shots_test.dart`.
- Слайды собирать самим Flutter-тестом (PIL нет): `store_shots_test.dart`, тег `appstore`, пропуск в `dart_test.yaml`; `tool/make_screenshots.sh` — генерация и сверка размеров.
- Размеры: iPhone 1206×2622, iPad 2064×2752 и 2752×2064, Duo 1398×2034 и 2853×2007, Mac 2880×1800; ru и en.

## Виток 6. После Нард: только iOS, манифест, свайп, экран запуска, графика
- Отдельный коммит незакоммиченных правок: Stockfish на iOS — динамический фреймворк (Podfile), плавные частицы, фон главного под колонкой Duo.
- Первый выпуск — только iOS: Mac убрать из политики, review notes, анкеты и рейтинга; `macstore_*.txt` — заготовка; в `PUBLISHING.md` — «Mac — отдельным обновлением».
- Кросс-промо Нард в сборках Apple выключено константой `Distribution`; тест-матрица.
- `PrivacyInfo.xcprivacy`: домены AppMetrica в `NSPrivacyTrackingDomains`.
- Политика: без Mac, примерный регион по IP, «(только Android)», RuStore + App Store.
- Анкета приватности, права на контент, App ID, defines, сборка, название — по дополнению.
- Свайп «назад» от левого края на всех push-экранах iOS; в партии — как кнопка «назад»; тест.
- Экран запуска iOS/macOS по механике Нард, своя картинка; `SplashGate`; тест `Contents.json`.
- Графика стора: сверка скриншотов, англ. iPhone/iPad, заголовок 5244×2950/3840×1646, поиск 3840×2560/1920×1280 (HTML + Playwright, `tool/store_art/`).
