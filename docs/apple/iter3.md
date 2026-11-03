# Виток 3. macOS и выпуск без деплоя

## Что сделано

### macOS
- `macos/` уже был; Stockfish (FFI-плагин через CocoaPods) собирается и линкуется под macOS без правок.
- **Песочница** — по факту release-сборки: `app-sandbox` + `network.client` (удалённый конфиг `https://nightdevcraft.ru/chess/config.json`). Больше ничего: звуки — из ассетов, Stockfish — в процессе приложения, `network.server` не нужен (оставлен только в Debug-entitlements шаблона — для `flutter run`). Проверено `codesign -d --entitlements` у собранного `Chess.app`.
- `PRODUCT_NAME = Chess` (было `chess`), `PRODUCT_COPYRIGHT = © 2026 NightDevCraft`; имя «Шахматы»/«Chess» — `macos/Runner/{ru,en}.lproj/InfoPlist.strings` + `LSHasLocalizedDisplayName`, `CFBundleLocalizations` en/ru.
- **Меню** — из Нард: «О программе», «Настройки…» ⌘, (только открывает раздел настроек — `AppMenuCommands` → `goBranch(settings)`), «Службы», «Скрыть», «Выйти»; «Правка» без «Найти», «Вставить и сохранить стиль», «Удалить»; «Вид» — только полноэкранный режим; «Окно» без вкладок (`NSWindow.allowsAutomaticWindowTabbing = false`). Русский — `ru.lproj/MainMenu.strings`.
- `LSApplicationCategoryType = public.app-category.board-games`, `ITSAppUsesNonExemptEncryption = false` (были), `NSHumanReadableCopyright`, подпись Automatic, `DEVELOPMENT_TEAM = 58F7JEH7HS` у всех таргетов macOS.
- **Настройки на Mac**: скрыты «Анонимная статистика» и «Вибрация»; «Оценить» и «Нарды» скрыты, пока нет ссылок App Store (виток 2).
- **Наборы на Mac** открыты без ролика (`Distribution.packsFree`, кнопка «Открыть бесплатно», как было); кнопок «смотреть ролик» за подсказку/отмену нет — без рекламного сервиса их и раньше не было.
- **Минимальный размер окна** — 390×560 (`contentMinSize` в `MainFlutterWindow.swift`), как в Нардах. Переполнений нет и ниже (проверено до 390×480), но при 560 партия с подписями игроков и кнопками ещё видна целиком.
- `macos/Runner/PrivacyInfo.xcprivacy`: `NSPrivacyTracking = false`, данные не собираются; File Timestamp / C617.1 из-за `fstat()` в Stockfish (как на iOS).
- Иконка macOS — та же пешка с короной, уже была.
- Новые файлы добавлены в `macos/Runner.xcodeproj` (`ChessApple.swift` — в витке 2).

### Архивы без деплоя
- `ios/ExportOptions.plist`, `macos/ExportOptions.plist`: `app-store-connect`, `automatic`, `teamID` 58F7JEH7HS, `uploadSymbols`.
- `tool/archive_release.sh <rustore|appstore|mac>` (из Нард) → `releases/<версия+сборка>/<цель>/` в корне репозитория (вне git по белому списку корневого `.gitignore`): AAB + `mapping.txt`, ipa + dSYM, pkg + dSYM; уже сложенную сборку не перезаписывает (новая загрузка — новый номер).
- `.vscode/tasks.json` (вне git): «📦 AAB», «📦 ipa», «📦 Mac», «🧪 ipa · демо-ключи», «🔍 ipa · без подписи», «🔍 Mac · без подписи»; прежняя задача «Дев · APK» оставлена, прежняя «RuStore · appbundle» заменена «📦 AAB» (тот же AAB, плюс проверка ключей и раскладка в `releases/`).

### `docs/apple/store/`
- `appstore_ru.txt`, `appstore_en.txt` (iOS), `macstore_ru.txt`, `macstore_en.txt` (Mac — без названия и подзаголовка, они общие на запись). Основа — `store/rustore_chess/description_ru.txt`, смысл не менялся. Добавлено только обязательное «Это игра без денег, без ставок и призов…» (как в Нардах). На Mac строка «Положите телефон или планшет между собой» заменена на «Садитесь вдвоём за один Mac» — про телефон на Mac писать нельзя.
- `apps/chess/tool/check_store_texts.dart` (из Нард): длины, ключевые слова в байтах, запрещённые слова — плюс `Stockfish`, `lichess`, `chess.com`, «азарт»; «выигрыш материала» (шахматный термин) разрешён, запрещён денежный выигрыш.
- `privacy_answers.md` (раздел 9 плейбука, события шахмат), `age_rating.md` (реклама — да, азарт — нет → 4+), `review_notes.txt` (en), `PUBLISHING.md`.

### Политика конфиденциальности
`docs/privacy/index.html` дополнен (не переписан): таблица «версия → что передаёт» (RuStore Android / App Store iOS / Mac — ничего), ATT и IDFA (запрос перед первым показом — ролика или межстраничной; где передумать), отчёты о сбоях, IDFV/IDFA в аналитике, раздел о детях с почтой. Редакция от 04.11.2026. **Файл вне git** (корневой `.gitignore` пропускает из `docs/` только `docs/apple/`) — правка лежит в рабочем дереве, публикует Андрей.

## Проверка
- `flutter analyze` — без замечаний.
- `flutter build macos --release` → `Chess.app` (113.9 MB); в бандле `ru.lproj/{InfoPlist,MainMenu}.strings`, `en.lproj`, `PrivacyInfo.xcprivacy`; entitlements: sandbox + network.client.
- `tool/build_release.sh mac --no-sign` — собрано.
- `dart run tool/check_store_texts.dart` — одна проблема: название `appstore_ru.txt` 32 символа при пределе 30 (см. блокеры). Остальное в пределах.
- Тесты: новый `test/golden/apple_test.dart` (эталоны Mac: главный экран, партия, настройки — в минимальном окне 390×560 и в 1280×800; ИИ — заглушка `quickBot`, часы подставные) — 6 из 6. Эталоны — `test/golden/goldens/apple/mac_*.png`.
- Для детерминизма эталонов добавлены подставные часы отрисовки доски `debugBoardClock` (`board_painter.dart`), как в Нардах; в приложении — `DateTime.now`.
- `test/golden/harness.dart`: `app()`/`shell()` принимают `config` (для Mac-конфига).

## Решения по сомнениям
- **Название 32 символа** — по решению не придумывал: в `appstore_ru.txt` оставлено «Шахматы — с компьютером и вдвоём», проверка его отмечает. Английское — перевод «Chess — vs Computer & for Two» (29).
- Подзаголовок, рекламный текст и ключевые слова сокращены из «краткого описания» и ключевых слов RuStore (ключевые слова ru — 87 байт: офлайн, задачи, мат в 2 хода, для детей, обучение, chess).
- Кнопка «Настройки…» в меню переименована из шаблонного «Preferences…» в «Settings…»/«Настройки…» — как в Нардах и в macOS 13+.
- `age_rating.md`: «Насилие» — «Нет» с оговоркой про анимацию боя армий (мультяшная схватка фигур); при сомнении — «мультяшное, редко», рейтинг всё равно 4+.

## Блокеры для Андрея
- Название «Шахматы — с компьютером и вдвоём» — 32 символа, в Connect максимум 30. Решить самому.

## Что посмотреть Андрею
- **Mac** (`flutter run -d macos` или «🔍 Mac · без подписи» и открыть `build/macos/Build/Products/Release/Chess.app`): меню по-русски на русской системе и по-английски на английской; ⌘, открывает настройки; в «Окне» нет вкладок; окно не сжимается меньше 390×560.
- **Настройки на Mac**: нет «Анонимной статистики», «Вибрации», «Оценить», «Нарды».
- **Коллекция → Наборы на Mac**: «Бесплатно» / «Открыть бесплатно», роликов нет.
- **Тексты**: `docs/apple/store/appstore_*.txt`, `macstore_*.txt`, `review_notes.txt`, `PUBLISHING.md`.
- **Политика**: `docs/privacy/index.html` — новая таблица в разделе 1, раздел 3 (ATT), 4 (отчёты о сбоях), 8 (дети).
- Эталоны Mac: `apps/chess/test/golden/goldens/apple/`.
