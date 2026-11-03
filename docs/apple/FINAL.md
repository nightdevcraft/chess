# Шахматы → App Store и Mac App Store: итог

Пять витков, пять коммитов на `main` (не запушены):

| Коммит | Виток |
|---|---|
| `b7d7aff` | 1. Тулчейн Android, adaptive_nav 0.15.1, без мёртвой рекламы и окна «Нравится игра?» |
| `c2bf2ed` | 2. Дистрибутивы и iOS по правилам App Store |
| `3ac9545` | 3. macOS и выпуск без деплоя |
| `8ff0235` | 4. iPhone Duo |
| `b2d3068` | 5. Скриншоты App Store и Mac App Store |

Подробности — `docs/apple/iter1.md` … `iter5.md`, план — `docs/apple/PLAN.md`.

## 1. Что посмотреть Андрею

### По экранам
| Экран | Устройство / поза | Что поменялось |
|---|---|---|
| После победы | Android | вместо окна «Нравится игра?» — сразу форма оценки RuStore (нет RuStore — страница игры); политика частоты прежняя |
| После победы | iOS, Mac | системное окно оценки Apple |
| Настройки | iOS | нет «Оценить» и «Нарды» (пока пусты `kAppStoreId`, `kNardyAppStoreUrl`); версия без секрета; в сборке `--allow-demo` — строка «Демо-ключи» |
| Настройки | Mac | ещё нет «Анонимной статистики» и «Вибрации» |
| Стикеры «Мат!» / «Спать пора» | iOS, Mac | без карточек Нард и Шумка, пока нет ссылок App Store |
| Коллекция → Наборы | Mac | «Открыть бесплатно», роликов нет (как было) |
| Ролик / межстраничная | iOS | окно ATT — перед первым показом (раньше — при первой загрузке рекламы) |
| Звук | iOS | не останавливает музыку других приложений (ambient) |
| Меню Mac | Mac | ru/en, «Настройки…» ⌘, открывает настройки, без вкладок и лишних пунктов шаблона; окно не меньше 390×560 |
| Главное меню, разделы, партия | iPhone Duo, все позы | кнопки шапок («В меню», шестерёнка, меню партии) — в системной колонке; на внутреннем в портрете шапки в строке статуса, не под часами |
| Партия | Duo, внешний экран | альбом — доска во всю ширину со строкой под ней; портрет — отступы сверху и снизу поровну |
| Меню партии | Duo, внешний экран в альбоме | прокручивается (переполнялось на 100 pt) |
| Всё остальное | обычный iPhone, iPad, Android | не менялось: 58 снимков телефона и планшета попиксельно совпадают с исходной RuStore-версией |

### Где проверить на симуляторе
- **ATT**: iOS-симулятор, `cd apps/chess && tool/build_release.sh appstore --allow-demo --no-sign` (или `flutter run --dart-define=CHESS_DIST=appstore --dart-define=CHESS_ALLOW_DEMO=true`) → Коллекция → любой стиль «Смотреть ролик» → окно ATT один раз; при «Не разрешать» ролик всё равно идёт. Сброс: удалить приложение.
- **Ролик за награду (открытие набора)**: Коллекция → Наборы → «Рим» → «Смотреть ролик» — счётчик «Ролик N из 6» растёт, после 6 набор открыт.
- **Duo на обоих экранах**: симулятор iPhone Duo в DeviceHub — внешний (портрет, альбом), раскрыть — внутренний (портрет, альбом); поворот посреди партии и пока ходит компьютер; «Вдвоём»; тап по строке статуса на длинном списке. Внутренний экран снимается только по UUID: `xcrun simctl io <device> enumerate`, затем `xcrun simctl io <device> screenshot --display=<UUID> file.png`.
- **Mac**: `flutter run -d macos` или задача «🔍 Mac · без подписи» → `apps/chess/build/macos/Build/Products/Release/Chess.app`.

## 2. Блокеры
1. **Название в Connect.** «Шахматы — с компьютером и вдвоём» (как в RuStore) — 32 символа, предел 30. По решению не придумывал: в `docs/apple/store/appstore_ru.txt` оставлено как есть, `dart run tool/check_store_texts.dart` это отмечает. Решить самому.
2. **Исходников слайдов RuStore нет** (только JPG; `tools/store/compose.py` в проекте отсутствует) — оформление скриншотов повторено по JPG, подписи переписаны дословно. Если исходники найдутся — сверить шрифт и отступы.
3. Не блокер, но не сделано по заданию буквально: debug-флаг `CHESS_SHOTS` и съёмка iPhone на симуляторе — все кадры сняты рендером вне устройства (на слайдах RuStore строки статуса нет; см. `iter5.md`).
4. Политика `docs/privacy/index.html` дописана, но **вне git** (корневой `.gitignore` пропускает из `docs/` только `docs/apple/`): правка лежит в рабочем дереве.

Flutter 3.47.1, Xcode 27.2 (финальный), JDK 25 Android Studio — хватило, ничего не обновлял.

## 3. Что сделать руками (раздел 11 плейбука)
1. **App ID** (developer.apple.com → Identifiers): Explicit `ru.nightdevcraft.chess`, все платформы, capabilities не нужны; служебный wildcard не удалять.
2. **Запись в App Store Connect**: New App → iOS, Primary Language Russian, bundle `ru.nightdevcraft.chess`, SKU `chess` → **Add Platform → macOS**; локализация English. Название — см. блокер 1.
3. **Блоки РСЯ для iOS** — фильтры тематик без 18+ (рейтинг 4+). В `.vscode/defines/appstore.local.json` блоки уже вписаны и отличаются от андроидных — проверить, что это iOS-блоки.
4. **Ключ AppMetrica для iOS** — отдельное приложение, не Android; `CHESS_METRICA_KEY` в `appstore.local.json` (сейчас задан и отличается от андроидного — проверить). `CHESS_AD_APP_OPEN` и `CHESS_APPSTORE_ID` там больше не читаются.
5. **`apps/chess/lib/app/env.dart`**: `kAppStoreId` — Apple ID из Connect (только цифры; тогда появятся «Оценить в App Store» и ссылка в тексте стикера); `kNardyAppStoreUrl` — Нарды в App Store (тогда появятся Нарды в настройках и под «Мат!»). Шумок — `kShumokAppStoreUrl` в `lib/features/progress/styles_catalog.dart`.
6. **Сертификаты**: Apple Development, Apple Distribution, Mac Installer Distribution (Xcode → Settings → Accounts → 58F7JEH7HS → Manage Certificates).
7. **Политика**: опубликовать `docs/privacy/index.html` на `https://nightdevcraft.ru/chess/privacy` (она же Support URL).
8. **Архивы**: из `apps/chess` — `tool/build_release.sh appstore && tool/archive_release.sh appstore`, `tool/build_release.sh mac && tool/archive_release.sh mac` (или задачи «📦 ipa», «📦 Mac»); результат — `releases/<версия+сборка>/` в корне. Из Xcode — только после `flutter build ios --release --config-only --dart-define-from-file=../../.vscode/defines/appstore.local.json`. Каждая загрузка — новый номер сборки в `pubspec.yaml`.
9. **TestFlight-чек-лист**: окно ATT перед первым роликом/межстраничной; боевой ролик реально показывается (новый блок РСЯ может первое время не отдавать — проверить до ревью); нет «Демо-ключи»; события в AppMetrica iOS; английская локаль (название «Chess»); Duo на обоих экранах; ход компьютера на всех уровнях; Mac — без рекламы, наборы бесплатно, ⌘,.
10. **Connect**: категория Games → Board; возрастной рейтинг — `docs/apple/store/age_rating.md`; приватность — `privacy_answers.md`; тексты — `appstore_*.txt` / `macstore_*.txt`; Review Notes — `review_notes.txt`; скриншоты — `apps/chess/store/appstore/` (пересобрать: `tool/make_screenshots.sh`); DSA — если ЕС не нужен, снять страны; шифрование/уведомления/общий ключ — пропустить; выпуск вручную. **Отправка на ревью**.

## 4. Пошагово
`docs/apple/store/PUBLISHING.md`.
