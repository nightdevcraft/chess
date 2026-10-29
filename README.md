# Шахматы — с компьютером и вдвоём

Офлайн-шахматы для Android, iOS/iPadOS и macOS от [NightDevCraft](https://nightdevcraft.ru).
Партии против Stockfish на трёх уровнях сложности, игра вдвоём на одном
устройстве, уроки, задачи и коллекция оформления. Интернет для игры не нужен.

## Возможности

- **Против компьютера.** Уровни «Новичок», «Любитель» и «Мастер» на движке
  [Stockfish](https://stockfishchess.org). Подсказка показывает лучший ход
  стрелкой.
- **Вдвоём на одном устройстве.** Доска не переворачивается: игроки сидят
  друг напротив друга (телефон и планшет).
- **Уроки и задачи** для начинающих: правила, нотация, маты в один-два хода.
- **Рейтинг** по Эло, достижения, награда дня и турнир недели.
- **Коллекция:** доски, армии фигур, след хода, эффекты победы и стикеры.
  Тематические наборы «Рим» (легионеры и варвары) и «Лес» (эльфы и орки)
  меняют доску, фигуры, интерфейс и звуки одним нажатием.
- **Адаптивный интерфейс** для телефона, планшета, складных устройств и
  десктопа.
- **Языки:** русский и английский.

## Структура

Репозиторий — pub workspace из трёх пакетов:

| Путь | Что внутри |
|---|---|
| `apps/chess` | Flutter-приложение |
| `packages/chess_engine` | Чистый Dart без Flutter: партия поверх [dartchess](https://pub.dev/packages/dartchess), итоги, уровни ИИ, UCI-клиент |
| `tools/sim` | CLI: бот против бота, калибровка уровней, генерация задач |

Движок не знает, откуда взялся Stockfish: `UciChannel` передаёт строки туда и
обратно. В приложении канал — плагин
[stockfish_chess_engine](https://pub.dev/packages/stockfish_chess_engine), в
`tools/sim` — системный процесс `stockfish`.

## Сборка

Нужен Flutter с Dart SDK 3.10 или новее.

```bash
flutter pub get            # один раз из корня репозитория
cd apps/chess
flutter run                # debug: дев-инструменты, демо-реклама
flutter run -d macos
```

Цели: Android, iOS 15+ и macOS 12+.

## Тесты

```bash
cd packages/chess_engine && dart test   # правила и окончания партий
cd apps/chess && flutter test            # приложение
```

Калибровка уровней (нужен Stockfish в системе, например `brew install stockfish`):

```bash
cd tools/sim && dart run bin/sim.dart ladder -n 40
```

## Лицензии

**Код** распространяется под [GNU GPL v3](LICENSE).

**Сторонние компоненты:**

| Компонент | Лицензия |
|---|---|
| [Stockfish](https://github.com/official-stockfish/Stockfish), включая сети NNUE | GPL v3 |
| [dartchess](https://github.com/lichess-org/dartchess) — правила, FEN, SAN | GPL v3 |
| Силуэты фигур cburnett (Colin M.L. Burnett, через Lichess) | GPL v2 или новее |
| Шрифты Onest, Forum, Marck Script | SIL Open Font License 1.1 |
| Частицы [Kenney Particle Pack](https://kenney.nl) | CC0 1.0 |
| Звуки армий с [OpenGameArt](https://opengameart.org) (StarNinjas, Fupi) | CC0 1.0 |

Полные тексты лежат в `apps/chess/assets/licenses/` и открываются в
приложении: «Настройки» → «Лицензии».

**Оригинальный арт** © NightDevCraft, все права защищены: стикеры и наборы
«Рим» и «Лес» (их армии, доски и фоны). Арт лежит в репозитории, чтобы проект
собирался. Использовать его в своих сборках и публиковать его нельзя. Для
своей версии замените его собственным. Полные условия и список файлов:
[`apps/chess/assets/licenses/art.txt`](apps/chess/assets/licenses/art.txt).
Остальная графика приложения распространяется вместе с кодом под GPL v3.

«Шахматы — с компьютером и вдвоём» и NightDevCraft — названия приложения и
автора. Форк публикуйте под своим названием.
