# Выпуск в App Store — Шахматы

**Первый выпуск — только iOS** (iPhone, iPad, iPhone Duo) с рекламой и
метрикой. Mac — отдельным обновлением в ту же запись (раздел 11); до него Mac
не упоминается ни в политике, ни в текстах, ни в заметках для ревью.

Пошагово, по порядку. Команда разработчика — **58F7JEH7HS**, bundle ID —
**`ru.nightdevcraft.chess`** (как в проекте и как `applicationId` на Android).
Тексты и ответы для Connect лежат рядом, в `docs/apple/store/`. Пути ниже —
от корня репозитория, команды сборки — из `apps/chess`.

## 1. App ID (developer.apple.com → Certificates, IDs & Profiles → Identifiers)

1. «+» → App IDs → App.
2. Description: `Chess`. Bundle ID: **Explicit**, `ru.nightdevcraft.chess`.
3. **Один App ID**: расширений (виджет, Live Activity, уведомления с медиа) у
   приложения нет. `RunnerTests` регистрировать не надо. Платформы — галочки по
   умолчанию.
4. Capabilities **не нужны**: ни Push, ни In-App Purchase, ни Game Center —
   ничего не отмечать.
5. Служебный wildcard (`XC Wildcard` / `*`), который создал Xcode, **не удалять**:
   на нём держатся профили разработки.

## 2. Запись в App Store Connect

1. Apps → «+» → New App.
   - Платформа: **iOS**.
   - Name: из `appstore_ru.txt` (`=== name ===`) — «Шахматы — с компьютером и
     вдвоём», как в RuStore. **32 символа при пределе 30**: Connect его не примет.
   - [ ] **Решить название** (≤ 30 символов) и поправить `appstore_ru.txt`.
   - Primary Language: **Russian**.
   - Bundle ID: `ru.nightdevcraft.chess`. SKU: `chess`.
   - User Access: Full Access.
2. Добавить локализацию **English (U.S.)**.
3. Платформу macOS сейчас **не добавлять** — см. раздел 11.

## 3. Ключи и ID в проекте

1. `.vscode/defines/appstore.local.json` уже заведён (образец —
   `appstore.example.json`). Проверить, что в нём:
   - `CHESS_DIST` = `appstore`;
   - `CHESS_AD_REWARDED`, `CHESS_AD_INTERSTITIAL`, `CHESS_AD_BANNER` — **блоки РСЯ
     для iOS** (не андроидные; сейчас они отличаются от `rustore.local.json` —
     похоже, уже iOS-блоки), с фильтрами тематик без 18+;
   - `CHESS_METRICA_KEY` — ключ приложения AppMetrica **для iOS** (отдельный от Android);
   - `CHESS_REMOTE_CONFIG_URL` — `https://nightdevcraft.ru/chess/config.json`
     (может быть пуст — тогда тот же боевой адрес, `kRemoteConfigUrl` в
     `env.dart`). Приложение читает конфиг с сервера; `docs/config/config.json` —
     локальная копия вне Git. Плашка обновления использует раздел `update`.
     Поднимайте `latest_build` после модерации.
   - `CHESS_AD_APP_OPEN` и `CHESS_APPSTORE_ID` больше не читаются — можно удалить.
2. `apps/chess/lib/app/env.dart`:
   - `kAppStoreId` — Apple ID приложения из Connect (App Information → Apple ID,
     только цифры). **Вписать после создания записи, до сборки.** Пока пусто, в
     настройках нет «Оценить в App Store», а в тексте стикера нет ссылки;
   - `kNardyAppStoreUrl` — в первом выпуске **ни на что не влияет**: ссылки на
     наши приложения (Нарды, Шумок) в сборках Apple выключены константой
     `kAppleCrossPromo = false` в `lib/core/config/distribution.dart`. Включить
     в одном из следующих обновлений — тогда же вписать ссылки Нард и
     `kShumokAppStoreUrl` (`lib/features/progress/styles_catalog.dart`).
     Набор стикеров в Telegram — не наше приложение, ссылка остаётся.
4. Опубликовать обновлённую политику: `docs/privacy/index.html` →
   `https://nightdevcraft.ru/chess/privacy` — **до отправки на ревью** (файл вне
   git, выкладывается руками).

## 4. App Information

- Category: **Games**, подкатегория **Board**. Вторая — не нужна.
- Content Rights: **«Да, содержит сторонний контент, и права на него есть»**
  (реклама РСЯ, шрифты OFL). «Нет» при рекламе — противоречие.
- Age Rating → ответы из `age_rating.md` (ожидаемо 4+).
- License Agreement: **стандартное** (Apple EULA), ничего не менять.

## 5. App Privacy

- Privacy Policy URL: **`https://nightdevcraft.ru/chess/privacy`** (политика уже
  выложена, п. 3.4).
- Ответы — `privacy_answers.md`: шесть типов данных, «Для отслеживания: Да» —
  у ID устройства и Рекламных данных.
- **После правок — «Опубликовать»** вверху раздела. Проверка: в предпросмотре
  есть блок «Данные, используемые для отслеживания».

## 6. Pricing and Availability

- Цена: бесплатно.
- **DSA / ЕС.** Если в приложении есть реклама, Apple может считать
  разработчика продавцом (trader) по закону ЕС о цифровых услугах и потребует
  адрес и телефон, которые будут видны на странице. Если Европа не нужна —
  в Availability снять страны ЕС, и статус trader не потребуется.
- Шифрование (Export Compliance): **пропустить** — в Info.plist
  `ITSAppUsesNonExemptEncryption = false`, вопрос не появится.
- App Store Server Notifications и App-Specific Shared Secret: **пропустить**
  (покупок нет).

## 7. Страница версии iOS

| Поле | Значение |
|---|---|
| Promotional Text, Description, Keywords, What's New | `appstore_ru.txt` / `appstore_en.txt` |
| Name, Subtitle | из `appstore_*.txt` |
| Screenshots | `apps/chess/store/appstore/` (`tool/make_screenshots.sh`) |
| Заголовок и результаты поиска | `apps/chess/store/appstore/header/` и `…/search/` (`tool/store_art/`) |
| Support URL | `https://nightdevcraft.ru/chess/privacy` (на странице почта nightdevcraft@yandex.ru) |
| Marketing URL | не нужен |
| Copyright | `© 2026 NightDevCraft` |
| App Review → Sign-in required | нет |
| App Review → Notes | `review_notes.txt` |
| Contact | имя, телефон, nightdevcraft@yandex.ru |
| Version Release | **Manually release this version** |

Перед вставкой — `cd apps/chess && dart run tool/check_store_texts.dart`
(длины, ключевые слова в байтах, запрещённые слова).

## 8. Сборка и архив

### Номер сборки

**Каждая загрузка в Connect — новый номер сборки, версия может остаться.**
После любой правки (в том числе манифеста приватности после отказа при
загрузке) — снова `+N` больше прежнего.
В `apps/chess/pubspec.yaml` обновите `version:`. Для этого выпуска она меняется
с `1.0.0+1` на `1.0.1+2`. Connect не примет второй раз тот же номер. Магазины
независимы, поэтому одну пару версии и номера можно использовать в обоих.
Синхронно обновите `kAppVersion` и `kAppBuild` в `apps/chess/lib/app/env.dart`.
Обе части сверяет `test/app_env_test.dart`.

### Скриптами (рекомендуется)

Из `apps/chess`:

```
cd apps/chess
tool/build_release.sh appstore && tool/archive_release.sh appstore   # ipa
```

или задачей VS Code «📦 ipa». То же без скрипта (путь к defines — от папки
приложения):

```
cd apps/chess
flutter build ipa --release --dart-define-from-file=../../.vscode/defines/appstore.local.json --export-options-plist=ios/ExportOptions.plist
```

Результат скрипта — в `releases/<версия+сборка>/appstore/` в корне репозитория
(ipa и dSYM; папка вне git).
Для RuStore — «📦 AAB»: AAB и mapping.txt.

- Нужны сертификаты: **Apple Development** и **Apple Distribution**. Без них скрипт останавливается с
  объяснением. Xcode → Settings → Accounts → команда → Manage Certificates → «+».
  Если сертификаты выдаёт облако Xcode — `CHESS_SKIP_CERT_CHECK=1`.
- Проверка без подписи: `tool/build_release.sh appstore --no-sign`.
- Внутренний тест с демо-рекламой: `tool/build_release.sh appstore --allow-demo`
  (в настройках «Демо-ключи»; **в магазин не отправлять**).
- Загрузка: Transporter (перетащить ipa) или Xcode Organizer.
- Поды — CocoaPods со статической линковкой (`use_frameworks! :linkage =>
  :static`), поэтому предупреждения «Upload Symbols Failed» про dSYM
  YandexMobileAds не будет. Исключение — Stockfish: он динамический фреймворк
  (иначе на iOS «symbol not found», см. `ios/Podfile`); его dSYM собирается
  вместе с приложением. `uploadSymbols` не выключать.

### Из Xcode (Product → Archive) — грабля

Архив из Xcode берёт флаги Dart (реклама, ключи) из
`ios/Flutter/Generated.xcconfig`, а его **переписывает последняя команда
flutter** — `flutter run`, `flutter test` на устройстве, сборка без ключей.
Архив после такой команды уйдёт без рекламы или с демо-блоками. Поэтому
прямо перед Product → Archive:

```
cd apps/chess
flutter build ios --release --config-only --dart-define-from-file=../../.vscode/defines/appstore.local.json
```

(Скрипт делает это сам и проверяет, что в Generated.xcconfig `CHESS_DIST=appstore`.)


## 9. TestFlight: проверить до отправки на ревью

На настоящем iPhone, сборка из TestFlight (боевые ключи):

- [ ] Окно ATT появляется при первом активном запуске до рекламы и метрики. Если Apple запросит видео, на физическом iPad с разрешёнными запросами и сброшенным решением запишите запуск «Шахмат», системное окно, ответ и начало партии. Приложите запись к ответу App Review и добавьте ссылку в Review Notes.
- [ ] Ролик за награду **боевым блоком реально показывается** и даёт награду.
      Новый блок РСЯ первое время может не отдавать рекламу — если ролика нет,
      ревьюер не откроет награду и может отклонить. Дождаться показов в кабинете РСЯ.
- [ ] В настройках **нет «Демо-ключи»**.
- [ ] События приходят в AppMetrica (iOS-приложение, раздел событий: `app_open`, `game_start`).
- [ ] Английская локаль телефона: название «Chess», интерфейс и окно ATT по-английски.
- [ ] iPhone Duo: внешний и внутренний экран, партия и меню, поворот посреди партии.
- [ ] Ход компьютера (Stockfish) на устройстве: все три уровня отвечают.
- [ ] Свайп от левого края возвращает назад на всех экранах; в партии — в меню, партия продолжается.
- [ ] Экран запуска — доска на весь экран, без белой вспышки (после переустановки: iOS кэширует старый).
- [ ] В настройках и под стикерами «Мат!» и «Спать пора» нет ссылок на Нарды и Шумок.

## 10. Отправка

Add for Review → Submit. После одобрения — Release This Version вручную.

## 11. Mac — отдельным обновлением

Код Mac в проекте есть и собирается (`flutter build macos --release`); в
первый выпуск он не входит. Когда iOS-версия выйдет:

1. Connect → запись «Шахматы» → **Add Platform → macOS** (тот же bundle ID,
   тот же Apple ID записи).
2. Тексты — `macstore_ru.txt` / `macstore_en.txt` (заготовка, сверить с
   актуальной iOS-версией), скриншоты Mac — `apps/chess/store/appstore/<ru|en>/mac/`.
3. Вернуть Mac в политику (`docs/privacy/index.html`: строка «Mac» в таблице
   «версия → что передаёт» — без рекламы и метрики), в `review_notes.txt`
   (раздел MAC: без рекламы и данных, наборы бесплатны, «Настройки…» ⌘,) и в
   `age_rating.md` (на Mac рекламы нет, рейтинг общий).
4. Анкета приватности — одна на запись, та же (Mac сам ничего не собирает,
   `macos/Runner/PrivacyInfo.xcprivacy` пустой).
5. Сертификат **Mac Installer Distribution**; сборка —
   `tool/build_release.sh mac && tool/archive_release.sh mac` (pkg), задача
   VS Code «📦 Mac». Из Xcode: сначала `flutter build macos --release`, затем в
   Signing & Capabilities — команда 58F7JEH7HS, «Automatically manage
   signing».
6. TestFlight для macOS: нет рекламы, наборы открываются без ролика,
   «Настройки…» ⌘, открывает настройки, меню по-русски на русской системе,
   ход компьютера работает в песочнице, экран запуска без белой вспышки.
