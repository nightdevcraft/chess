/// Параметры силы бота для Stockfish.
final class BotConfig {
  const BotConfig({
    this.skill = 20,
    this.elo,
    this.depth,
    this.movetimeMs,
    this.randomRate = 0,
  }) : assert(depth != null || movetimeMs != null, 'нужна глубина или время');

  /// `Skill Level` Stockfish, 0–20. Ниже 20 движок сам выбирает слабые ходы
  /// из нескольких вариантов.
  final int skill;

  /// `UCI_Elo` при `UCI_LimitStrength`. `null` — без ограничения по Эло.
  /// Stockfish принимает не ниже 1320, поэтому слабые уровни задаются
  /// [skill] и [depth].
  final int? elo;

  /// Глубина поиска, полуходов.
  final int? depth;

  /// Время на ход, мс.
  final int? movetimeMs;

  /// Доля ходов, сыгранных случайно, — «человеческие» зевки новичка.
  final double randomRate;

  /// UCI-опции. Отправляются перед каждым поиском целиком: опции у движка
  /// «липкие», а подсказка между ходами бота включает полную силу.
  Map<String, Object> get uciOptions => {
        'Skill Level': skill,
        'UCI_LimitStrength': elo != null,
        'UCI_Elo': ?elo,
      };
}

/// Полная сила — для подсказок и разбора партии.
const BotConfig kFullStrength = BotConfig(depth: 14, movetimeMs: 1500);

/// Уровни ИИ. Рейтинги уровней — как в Нардах (800 / 1200 / 1600): рейтинг
/// игрока считается тем же кодом.
///
/// Параметры — стартовые; их калибрует лестница `tools/sim ladder`: каждый
/// уровень должен уверенно обыгрывать предыдущий.
enum BotLevel {
  novice(800, BotConfig(skill: 0, depth: 2, randomRate: 0.05)),
  amateur(1200, BotConfig(skill: 1, depth: 3)),
  master(1600, BotConfig(skill: 20, elo: 1900, movetimeMs: 500));

  const BotLevel(this.rating, this.config);

  /// Рейтинг уровня для расчёта Эло игрока.
  final double rating;
  final BotConfig config;
}
