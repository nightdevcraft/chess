# Выпуск в App Store и Mac App Store — Шахматы

Пошагово, по порядку. Команда разработчика — **58F7JEH7HS**, bundle ID —
**`ru.nightdevcraft.chess`** (один на iOS и macOS, как `applicationId` на Android).
Тексты и ответы для Connect лежат рядом, в `docs/apple/store/`. Пути ниже —
от корня репозитория, команды сборки — из `apps/chess`.

## 1. App ID (developer.apple.com → Certificates, IDs & Profiles → Identifiers)

1. «+» → App IDs → App.
2. Description: `Chess`. Bundle ID: **Explicit**, `ru.nightdevcraft.chess`.
3. Платформы: все (iOS, iPadOS, macOS — галочки по умолчанию).
4. Capabilities **не нужны**: ни Push, ни In-App Purchase, ни Game Center —
   ничего не отмечать (песочница Mac и сеть — это entitlements, не capabilities).
5. Служебный wildcard (`XC Wildcard` / `*`), который создал Xcode, **не удалять**:
   на нём держатся профили разработки.

## 2. Запись в App Store Connect

1. Apps → «+» → New App.
   - Платформа: **iOS**.
   - Name: из `appstore_ru.txt` (`=== name ===`) — «Шахматы — с компьютером и
     вдвоём», как в RuStore. **32 символа при пределе 30**: Connect его не примет.
     Название не придумывалось — решить самому (см. блокеры в `docs/apple/FINAL.md`)
     и поправить `appstore_ru.txt`.
   - Primary Language: **Russian**.
   - Bundle ID: `ru.nightdevcraft.chess`. SKU: `chess`.
   - User Access: Full Access.
2. В записи: **Add Platform → macOS**. Запись одна, Apple ID один на обе
   платформы, bundle ID тот же.
3. Добавить локализацию **English (U.S.)**.

## 3. Ключи и ID в проекте

1. `.vscode/defines/appstore.local.json` уже заведён (образец —
   `appstore.example.json`). Проверить, что в нём:
   - `CHESS_DIST` = `appstore`;
   - `CHESS_AD_REWARDED`, `CHESS_AD_INTERSTITIAL`, `CHESS_AD_BANNER` — **блоки РСЯ
     для iOS** (не андроидные; сейчас они отличаются от `rustore.local.json` —
     похоже, уже iOS-блоки), с фильтрами тематик без 18+;
   - `CHESS_METRICA_KEY` — ключ приложения AppMetrica **для iOS** (отдельный от Android);
   - `CHESS_REMOTE_CONFIG_URL` — `https://nightdevcraft.ru/chess/config.json`; Mac-сборка
     берёт отсюда только этот адрес.
   - `CHESS_AD_APP_OPEN` и `CHESS_APPSTORE_ID` больше не читаются — можно удалить.
2. `apps/chess/lib/app/env.dart`:
   - `kAppStoreId` — Apple ID приложения из Connect (App Information → Apple ID,
     только цифры). Пока пусто, в настройках нет «Оценить в App Store», а в тексте
     стикера нет ссылки;
   - `kNardyAppStoreUrl` — `https://apps.apple.com/app/id…` Нард. Пока пусто, Нард
     нет ни в настройках, ни под стикером «Мат!».
3. `apps/chess/lib/features/progress/styles_catalog.dart`: `kShumokAppStoreUrl` —
   Шумок в App Store (пусто — карточки под стикером «Спать пора» нет).
4. Опубликовать обновлённую политику: `docs/privacy/index.html` →
   `https://nightdevcraft.ru/chess/privacy` (раздел про App Store и Mac).

## 4. App Information

- Category: **Games**, подкатегория **Board**. Вторая — не нужна.
- Content Rights: «Does not contain, show, or access third-party content».
- Age Rating → ответы из `age_rating.md` (ожидаемо 4+).
- License Agreement: **стандартное** (Apple EULA), ничего не менять.

## 5. App Privacy

- Privacy Policy URL: **`https://nightdevcraft.ru/chess/privacy`**.
- Ответы — `privacy_answers.md`. Они общие для iOS и Mac (одна запись).

## 6. Pricing and Availability

- Цена: бесплатно.
- **DSA / ЕС.** Если в приложении есть реклама, Apple может считать
  разработчика продавцом (trader) по закону ЕС о цифровых услугах и потребует
  адрес и телефон, которые будут видны на странице. Если Европа не нужна —
  в Availability снять страны ЕС, и статус trader не потребуется.
- Шифрование (Export Compliance): **пропустить** — в Info.plist обеих платформ
  `ITSAppUsesNonExemptEncryption = false`, вопрос не появится.
- App Store Server Notifications и App-Specific Shared Secret: **пропустить**
  (покупок нет).

## 7. Страница версии (iOS и отдельно macOS)

| Поле | iOS | macOS |
|---|---|---|
| Promotional Text, Description, Keywords, What's New | `appstore_ru.txt` / `appstore_en.txt` | `macstore_ru.txt` / `macstore_en.txt` |
| Name, Subtitle | общие, из `appstore_*.txt` | — |
| Support URL | `https://nightdevcraft.ru/chess/privacy` (на странице почта nightdevcraft@yandex.ru) | то же |
| Marketing URL | не нужен | — |
| Copyright | `© 2026 NightDevCraft` | то же |
| App Review → Sign-in required | нет | нет |
| App Review → Notes | `review_notes.txt` | то же |
| Contact | имя, телефон, nightdevcraft@yandex.ru | то же |
| Version Release | **Manually release this version** | то же |

Перед вставкой — `cd apps/chess && dart run tool/check_store_texts.dart`
(длины, ключевые слова в байтах, запрещённые слова).

## 8. Сборка и архив

### Номер сборки

**Каждая загрузка в Connect — новый номер сборки, версия может остаться.**
В `apps/chess/pubspec.yaml`: `version: 1.0.0+1` → `1.0.0+2` → … Connect
не примет второй раз тот же номер. Если номер `+1` уже ушёл в RuStore — для
Apple можно начать с него же (магазины независимы). Версия (`1.0.0`) меняется только для нового
выпуска; тогда же — `kAppVersion` в `env.dart` (тест сверяет только версию,
номер сборки — нет). Номер у iOS и macOS может совпадать.

### Скриптами (рекомендуется)

Из `apps/chess`:

```
tool/build_release.sh appstore && tool/archive_release.sh appstore   # ipa
tool/build_release.sh mac && tool/archive_release.sh mac             # pkg
```

или задачами VS Code «📦 ipa» и «📦 Mac». Результат — в
`releases/<версия+сборка>/<appstore|mac>/` в корне репозитория (ipa/pkg и dSYM; папка вне git).
Для RuStore — «📦 AAB»: AAB и mapping.txt.

- Нужны сертификаты: **Apple Development** и **Apple Distribution**, для Mac
  ещё **Mac Installer Distribution**. Без них скрипт останавливается с
  объяснением. Xcode → Settings → Accounts → команда → Manage Certificates → «+».
  Если сертификаты выдаёт облако Xcode — `CHESS_SKIP_CERT_CHECK=1`.
- Проверка без подписи: `tool/build_release.sh appstore --no-sign`.
- Внутренний тест с демо-рекламой: `tool/build_release.sh appstore --allow-demo`
  (в настройках «Демо-ключи»; **в магазин не отправлять**).
- Загрузка: Transporter (перетащить ipa/pkg) или Xcode Organizer.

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

Для Mac из Xcode: сначала `flutter build macos --release`, затем в
Signing & Capabilities таргета Runner — команда 58F7JEH7HS, «Automatically
manage signing»; если там «Sign to Run Locally», выбрать «Development».

## 9. TestFlight: проверить до отправки на ревью

На настоящем iPhone, сборка из TestFlight (боевые ключи):

- [ ] Окно ATT появляется **перед первым роликом или межстраничной**, не на старте; текст наш.
- [ ] Ролик за награду **боевым блоком реально показывается** и даёт награду.
      Новый блок РСЯ первое время может не отдавать рекламу — если ролика нет,
      ревьюер не откроет награду и может отклонить. Дождаться показов в кабинете РСЯ.
- [ ] В настройках **нет «Демо-ключи»**.
- [ ] События приходят в AppMetrica (iOS-приложение, раздел событий: `app_open`, `game_start`).
- [ ] Английская локаль телефона: название «Chess», интерфейс и окно ATT по-английски.
- [ ] iPhone Duo: внешний и внутренний экран, партия и меню, поворот посреди партии.
- [ ] Ход компьютера (Stockfish) на устройстве: все три уровня отвечают.
- [ ] Mac (TestFlight для macOS): нет рекламы, наборы открываются без ролика, «Настройки…» ⌘, открывает настройки, меню по-русски на русской системе, ход компьютера работает в песочнице.

## 10. Отправка

Add for Review → Submit. После одобрения — Release This Version вручную.
