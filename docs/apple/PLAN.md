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
