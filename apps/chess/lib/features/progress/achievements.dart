import 'package:chess/l10n/l10n.dart';

/// Достижения. Условия проверяются по итогу партии и по накопленной
/// статистике (см. `Progress.apply`). Id достижений — наследие Нард: на них
/// ссылаются стикеры и сохранённый прогресс, поэтому id прежние, а условия
/// шахматные (`first_mars` — первый мат, `doubles_3` — мат конём).
final class Achievement {
  const Achievement(this.id, this.title, this.description, {this.secret = false});

  final String id;
  final Tr title;
  final Tr description;

  /// Секретное: название и условие видны только после получения.
  final bool secret;
}

const List<Achievement> kAchievements = [
  Achievement(
    'first_win',
    Tr('Первая победа', 'First win'),
    Tr('Выиграйте партию у компьютера.', 'Win a game against the computer.'),
  ),
  Achievement('first_mars', Tr('Мат!', 'Checkmate!'), Tr('Поставьте мат компьютеру.', 'Checkmate the computer.')),
  Achievement('beat_amateur', Tr('Не любитель', 'No amateur'), Tr('Обыграйте «Любителя».', 'Beat the Amateur.')),
  Achievement(
    'beat_master',
    Tr('Сильнее Мастера', 'Outplayed the Master'),
    Tr('Обыграйте «Мастера».', 'Beat the Master.'),
  ),
  Achievement(
    'mars_master',
    Tr('Мат Мастеру', 'Mate for the Master'),
    Tr('Поставьте мат «Мастеру».', 'Checkmate the Master.'),
  ),
  Achievement(
    'master_no_hints',
    Tr('Своим умом', 'No help needed'),
    Tr('Обыграйте «Мастера» без единой подсказки.', 'Beat the Master without using a hint.'),
  ),
  Achievement('streak_3', Tr('Серия', 'On a streak'), Tr('Выиграйте три партии подряд.', 'Win three games in a row.')),
  Achievement(
    'streak_7',
    Tr('Семь из семи', 'Seven for seven'),
    Tr('Выиграйте семь партий подряд.', 'Win seven games in a row.'),
  ),
  Achievement('games_10', Tr('Завсегдатай', 'Regular'), Tr('Сыграйте 10 партий.', 'Play 10 games.')),
  Achievement('games_50', Tr('Шахматист', 'Seasoned player'), Tr('Сыграйте 50 партий.', 'Play 50 games.')),
  Achievement('games_200', Tr('Двести партий', 'Two hundred games'), Tr('Сыграйте 200 партий.', 'Play 200 games.')),
  Achievement('wins_25', Tr('Четверть сотни', 'Quarter century'), Tr('Выиграйте 25 партий.', 'Win 25 games.')),
  Achievement(
    'comeback',
    Tr('Камбэк', 'Comeback'),
    Tr(
      'Выиграйте партию, в которой вы отставали на пять пешек или больше.',
      'Win a game after falling five pawns or more behind.',
    ),
  ),
  Achievement(
    'quick',
    Tr('Блиц', 'Blitz'),
    Tr('Выиграйте партию меньше чем за 25 ходов.', 'Win a game in under 25 moves.'),
  ),
  Achievement(
    'marathon',
    Tr('Марафон', 'Marathon'),
    Tr('Сыграйте партию длиннее 80 ходов.', 'Play a game longer than 80 moves.'),
  ),
  Achievement(
    'doubles_3',
    Tr('Кавалерист', 'Cavalry charge'),
    Tr('Поставьте мат конём.', 'Deliver checkmate with a knight.'),
  ),
  Achievement(
    'second_hand',
    Tr('Вторым номером', 'Second in line'),
    Tr('Выиграйте, играя чёрными.', 'Win playing as Black.'),
  ),
  Achievement(
    'last_roll_draw',
    Tr('Пат-спасение', 'Stalemate escape'),
    Tr(
      'Спасите патом партию, в которой отставали на три пешки и больше.',
      'Save a lost game with stalemate when three pawns or more behind.',
    ),
    secret: true,
  ),
  Achievement('promotion', Tr('Новый ферзь', 'New queen'), Tr('Проведите пешку в ферзи.', 'Promote a pawn.')),
  Achievement(
    'night_owl',
    Tr('Сова', 'Night owl'),
    Tr('Сыграйте партию между полуночью и пятью утра.', 'Play a game between midnight and 5 a.m.'),
    secret: true,
  ),
  Achievement('tutorial', Tr('Выпускник', 'Graduate'), Tr('Пройдите обучение.', 'Complete the tutorial.')),
  Achievement('puzzles_10', Tr('Решатель', 'Solver'), Tr('Решите 10 задач.', 'Solve 10 puzzles.')),
  Achievement(
    'puzzles_50',
    Tr('Гроссмейстер задач', 'Puzzle grandmaster'),
    Tr('Решите 50 задач.', 'Solve 50 puzzles.'),
  ),
  Achievement(
    'daily_7',
    Tr('Каждый день', 'Every day'),
    Tr('Заберите награду седьмого дня.', 'Claim the day 7 daily reward.'),
  ),
  Achievement('styles_3', Tr('Коллекционер', 'Collector'), Tr('Откройте три стиля.', 'Unlock three styles.')),
  Achievement('styles_all', Tr('Вся коллекция', 'Full collection'), Tr('Откройте все стили.', 'Unlock all styles.')),
  Achievement(
    'tournament',
    Tr('Турнир недели', 'Weekly tournament'),
    Tr('Выиграйте турнир недели.', 'Win the weekly tournament.'),
  ),
];

Achievement? achievementById(String id) {
  for (final a in kAchievements) {
    if (a.id == id) return a;
  }
  return null;
}
