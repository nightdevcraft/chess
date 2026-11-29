import 'dart:math';

import 'package:chess/features/events/seasonal_events.dart';
import 'package:chess/features/game/match_controller.dart';
import 'package:chess/features/progress/styles_catalog.dart';
import 'package:chess_engine/chess_engine.dart';

/// Статистика против одного уровня.
final class LevelStats {
  const LevelStats({
    this.played = 0,
    this.wins = 0,
    this.draws = 0,
    this.marsWins = 0,
    this.marsLosses = 0,
    this.pointsFor = 0,
    this.pointsAgainst = 0,
  });

  final int played;
  final int wins;
  final int draws;
  final int marsWins;
  final int marsLosses;
  final int pointsFor;
  final int pointsAgainst;

  int get losses => played - wins - draws;

  LevelStats add(MatchSummary s) {
    final won = s.humanWon;
    final lost = !won && !s.isDraw;
    return LevelStats(
      played: played + 1,
      wins: wins + (won ? 1 : 0),
      draws: draws + (s.isDraw ? 1 : 0),
      marsWins: marsWins + (won && s.checkmate ? 1 : 0),
      marsLosses: marsLosses + (lost && s.checkmate ? 1 : 0),
      pointsFor: pointsFor + (won ? 1 : 0),
      pointsAgainst: pointsAgainst + (lost ? 1 : 0),
    );
  }

  Map<String, int> toJson() => {
    'p': played,
    'w': wins,
    'd': draws,
    'mw': marsWins,
    'ml': marsLosses,
    'pf': pointsFor,
    'pa': pointsAgainst,
  };

  factory LevelStats.fromJson(Object? j) {
    if (j is! Map) return const LevelStats();
    int v(String k) => _int(j[k]) ?? 0;
    return LevelStats(
      played: v('p'),
      wins: v('w'),
      draws: v('d'),
      marsWins: v('mw'),
      marsLosses: v('ml'),
      pointsFor: v('pf'),
      pointsAgainst: v('pa'),
    );
  }
}

/// Номер недели для турнира: понедельник как начало.
String weekId(DateTime t) {
  final monday = DateTime(t.year, t.month, t.day).subtract(Duration(days: t.weekday - 1));
  return '${monday.year}-${monday.month.toString().padLeft(2, '0')}-${monday.day.toString().padLeft(2, '0')}';
}

String dayId(DateTime t) => '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

/// Турнир недели: пять партий против «Мастера», для победы нужно три.
final class Tournament {
  const Tournament({required this.week, this.played = 0, this.wins = 0, this.claimed = false});

  static const int games = 5;
  static const int winsNeeded = 3;

  final String week;
  final int played;
  final int wins;
  final bool claimed;

  /// Окончен: приз взят, партии кончились или победить уже нельзя.
  bool get finished => wins >= winsNeeded || played >= games || (played - wins) > (games - winsNeeded);
  bool get won => wins >= winsNeeded;

  Map<String, Object> toJson() => {'week': week, 'played': played, 'wins': wins, 'claimed': claimed};

  factory Tournament.fromJson(Object? j, String currentWeek) {
    if (j is! Map) return Tournament(week: currentWeek);
    final week = j['week'];
    // Турнир «из будущего» (часы переводили вперёд): эта неделя закрыта,
    // иначе турнир можно было бы проходить заново, листая календарь.
    if (week is String && week.compareTo(currentWeek) > 0) {
      return Tournament(week: currentWeek, played: games, claimed: true);
    }
    if (week != currentWeek) return Tournament(week: currentWeek);
    return Tournament(
      week: currentWeek,
      played: _int(j['played']) ?? 0,
      wins: _int(j['wins']) ?? 0,
      claimed: _bool(j['claimed']) ?? false,
    );
  }
}

/// Задания идущего ивента: счётчики партий этого сезона и выполненное.
/// Новый сезон (другой [key]) начинается с нуля.
final class SeasonProgress {
  const SeasonProgress({
    required this.key,
    this.games = 0,
    this.wins = 0,
    this.mateWins = 0,
    this.done = const {},
    this.hintRewards = const {},
  });

  /// `halloween-2026`.
  final String key;
  final int games;
  final int wins;

  /// Победы матом.
  final int mateWins;

  /// Id выполненных заданий.
  final Set<String> done;

  /// Выполненные задания, за которые выданы подсказки вместо предмета.
  final Set<String> hintRewards;

  int count(QuestKind k) => switch (k) {
    QuestKind.games => games,
    QuestKind.wins => wins,
    QuestKind.mateWins => mateWins,
    // Считается по выполненным заданиям, см. [Progress.applyMatch].
    QuestKind.all => 0,
  };

  SeasonProgress add(MatchSummary s) {
    final won = s.humanWon;
    return SeasonProgress(
      key: key,
      games: games + 1,
      wins: wins + (won ? 1 : 0),
      mateWins: mateWins + (won && s.checkmate ? 1 : 0),
      done: done,
      hintRewards: hintRewards,
    );
  }

  SeasonProgress withDone(String questId, {required bool earnedHints}) => SeasonProgress(
    key: key,
    games: games,
    wins: wins,
    mateWins: mateWins,
    done: {...done, questId},
    hintRewards: earnedHints ? {...hintRewards, questId} : hintRewards,
  );

  Map<String, Object> toJson() => {
    'key': key,
    'g': games,
    'w': wins,
    'm': mateWins,
    'done': done.toList(),
    if (hintRewards.isNotEmpty) 'hintRewards': hintRewards.toList(),
  };

  static SeasonProgress? fromJson(Object? j) {
    if (j is! Map || j['key'] is! String) return null;
    Set<String> questIds(Object? value) => value is List ? value.whereType<String>().toSet() : const <String>{};
    return SeasonProgress(
      key: j['key'] as String,
      games: _int(j['g']) ?? 0,
      wins: _int(j['w']) ?? 0,
      mateWins: _int(j['m']) ?? 0,
      done: questIds(j['done']),
      hintRewards: questIds(j['hintRewards']),
    );
  }
}

/// Итог применения события: что нового открылось — для тостов.
final class ProgressDelta {
  const ProgressDelta({this.achievements = const [], this.styles = const [], this.hints = 0, this.quests = const []});

  final List<String> achievements;
  final List<String> styles;
  final int hints;

  /// Выполненные задания ивента.
  final List<String> quests;

  bool get isEmpty => achievements.isEmpty && styles.isEmpty && hints == 0 && quests.isEmpty;
}

/// Весь прогресс игрока. Неизменяемый; каждое событие даёт новый объект и
/// список того, что открылось.
final class Progress {
  const Progress({
    this.byLevel = const {},
    this.streak = 0,
    this.bestStreak = 0,
    this.rating = 1000,
    this.achievements = const {},
    this.styles = const {'night'},
    this.hints = 3,
    this.dailyStreak = 0,
    this.dailyLast,
    this.tournament,
    this.puzzlesSolved = const {},
    this.tutorialDone = false,
    this.events = const {},
    this.seasons = const {},
    this.packAds = const {},
  });

  final Map<BotLevel, LevelStats> byLevel;

  /// Просмотрено роликов к набору (iOS): id набора → сколько.
  final Map<String, int> packAds;
  final int streak;
  final int bestStreak;

  /// Рейтинг против ИИ (Эло): уровни — 800 / 1200 / 1600.
  final double rating;
  final Set<String> achievements;
  final Set<String> styles;

  /// Бесплатные подсказки. Кончились — подсказка за ролик.
  final int hints;
  final int dailyStreak;

  /// День последней забранной награды (`yyyy-mm-dd`).
  final String? dailyLast;
  final Tournament? tournament;
  final Set<String> puzzlesSolved;
  final bool tutorialDone;

  /// Случившиеся события для стикеров (`ProgressEvent`), которых нет среди
  /// достижений: первая подсказка, партия вдвоём, первое поражение…
  final Set<String> events;

  /// Прогресс каждого сезона, в котором игрок играл.
  final Map<String, SeasonProgress> seasons;

  /// Счётчики и выполненные задания сезона [s]; другой сезон — с нуля.
  SeasonProgress seasonFor(Season s) => seasons[s.key] ?? SeasonProgress(key: s.key);

  static const Map<BotLevel, double> levelRating = {
    BotLevel.novice: 800,
    BotLevel.amateur: 1200,
    BotLevel.master: 1600,
  };

  LevelStats stats(BotLevel l) => byLevel[l] ?? const LevelStats();

  int get played => byLevel.values.fold(0, (a, s) => a + s.played);
  int get wins => byLevel.values.fold(0, (a, s) => a + s.wins);
  int get marsWins => byLevel.values.fold(0, (a, s) => a + s.marsWins);

  /// Предмет коллекции открыт: стартовые — всегда, остальные — из [styles].
  bool owns(String id) => styles.contains(id) || (collectionItem(id)?.isFree ?? false);

  /// Сколько сделано к условию [item] и сколько нужно — для полоски
  /// прогресса на карточке. `null` — у условия нет счёта.
  (int, int)? progressToward(CollectionItem item) => switch (item.unlock) {
    UnlockKind.wins => (wins, item.count),
    UnlockKind.streak => (bestStreak, item.count),
    UnlockKind.puzzles => (puzzlesSolved.length, item.count),
    UnlockKind.games => (played, item.count),
    UnlockKind.marsWins => (marsWins, item.count),
    UnlockKind.rating => (rating.round(), item.count),
    UnlockKind.achievements => (achievements.length, item.count),
    _ => null,
  };

  Progress copyWith({
    Map<BotLevel, LevelStats>? byLevel,
    int? streak,
    int? bestStreak,
    double? rating,
    Set<String>? achievements,
    Set<String>? styles,
    int? hints,
    int? dailyStreak,
    String? dailyLast,
    Tournament? tournament,
    Set<String>? puzzlesSolved,
    bool? tutorialDone,
    Set<String>? events,
    Map<String, SeasonProgress>? seasons,
    Map<String, int>? packAds,
  }) => Progress(
    byLevel: byLevel ?? this.byLevel,
    streak: streak ?? this.streak,
    bestStreak: bestStreak ?? this.bestStreak,
    rating: rating ?? this.rating,
    achievements: achievements ?? this.achievements,
    styles: styles ?? this.styles,
    hints: hints ?? this.hints,
    dailyStreak: dailyStreak ?? this.dailyStreak,
    dailyLast: dailyLast ?? this.dailyLast,
    tournament: tournament ?? this.tournament,
    puzzlesSolved: puzzlesSolved ?? this.puzzlesSolved,
    tutorialDone: tutorialDone ?? this.tutorialDone,
    events: events ?? this.events,
    seasons: seasons ?? this.seasons,
    packAds: packAds ?? this.packAds,
  );

  // ------------------------------------------------------------- партия

  /// Партия окончена. [inTournament] — сыграна в зачёт турнира недели;
  /// [season] — идущий ивент, партия идёт в зачёт его заданий.
  (Progress, ProgressDelta) applyMatch(MatchSummary s, {bool inTournament = false, DateTime? now, Season? season}) {
    final t = now ?? s.finishedAt ?? DateTime.now();
    final levelStats = {...byLevel, s.level: stats(s.level).add(s)};
    final won = s.humanWon;
    final lost = !won && !s.isDraw;
    // Серия — победы подряд: ничья её обрывает так же, как поражение.
    final newStreak = won ? streak + 1 : 0;
    final expected = 1 / (1 + pow(10, (levelRating[s.level]! - rating) / 400));
    final score = won ? 1.0 : (s.isDraw ? 0.5 : 0.0);
    var next = copyWith(
      byLevel: levelStats,
      streak: newStreak,
      bestStreak: max(bestStreak, newStreak),
      rating: rating + 24 * (score - expected),
      events: {
        ...events,
        if (s.promotions > 0) ProgressEvent.bearOff,
        if (lost) ProgressEvent.loss,
        // Серия нулевая, а партии были — значит, прошлая проиграна.
        if (won && streak == 0 && played > 0 && events.contains(ProgressEvent.loss)) ProgressEvent.rematch,
      },
    );
    // Партия, начатая на прошлой неделе, в турнир новой недели не идёт.
    final sameWeek = s.startedAt == null || weekId(s.startedAt!) == weekId(t);
    if (inTournament && sameWeek) {
      final cur = tournament != null && tournament!.week == weekId(t) ? tournament! : Tournament(week: weekId(t));
      if (!cur.finished) {
        next = next.copyWith(
          tournament: Tournament(week: cur.week, played: cur.played + 1, wins: cur.wins + (won ? 1 : 0)),
        );
      }
    }

    final earned = <String>{};
    void check(String id, bool cond) {
      if (cond && !next.achievements.contains(id)) earned.add(id);
    }

    final total = next.played;
    final totalWins = next.wins;
    check('first_win', won);
    check('first_mars', won && s.checkmate);
    check('beat_amateur', won && s.level == BotLevel.amateur);
    check('beat_master', won && s.level == BotLevel.master);
    check('mars_master', won && s.checkmate && s.level == BotLevel.master);
    check('master_no_hints', won && s.level == BotLevel.master && s.usedHints == 0);
    check('streak_3', newStreak >= 3);
    check('streak_7', newStreak >= 7);
    check('games_10', total >= 10);
    check('games_50', total >= 50);
    check('games_200', total >= 200);
    check('wins_25', totalWins >= 25);
    check('comeback', won && s.maxDeficit >= 5);
    check('quick', won && s.turns < 25);
    check('marathon', s.turns > 80);
    check('doubles_3', s.mateBy == Role.knight);
    check('second_hand', won && s.human == Side.black);
    // Пат-спасение: партия была проиграна по материалу и к концу осталась
    // такой, а пат её спас.
    check('last_roll_draw', s.result.end == GameEnd.stalemate && s.finalBalance <= -3);
    check('promotion', s.promotions > 0);
    check('night_owl', t.hour < 5);

    next = next.copyWith(achievements: {...next.achievements, ...earned});

    // Ивент: партия — в счётчики сезона, выполненные задания дают награды.
    final quests = <String>[];
    final seasonStyles = <String>[];
    var seasonHints = 0;
    if (season != null && season.contains(t)) {
      var sp = next.seasonFor(season).add(s);
      for (final q in season.event.quests) {
        // «Все задания» стоит последним и видит выполненные выше.
        final ok = q.kind == QuestKind.all
            ? season.event.quests.every((x) => x.kind == QuestKind.all || sp.done.contains(x.id))
            : sp.count(q.kind) >= q.count;
        if (sp.done.contains(q.id) || !ok) continue;
        // Предмет уже есть (прошлый сезон, ролик) — подсказки вместо него.
        final earnedHints = next.owns(q.reward) || seasonStyles.contains(q.reward);
        sp = sp.withDone(q.id, earnedHints: earnedHints);
        quests.add(q.id);
        if (earnedHints) {
          seasonHints += kQuestRepeatHints;
        } else {
          seasonStyles.add(q.reward);
        }
      }
      next = next.copyWith(
        seasons: {...next.seasons, sp.key: sp},
        styles: {...next.styles, ...seasonStyles},
        hints: next.hints + seasonHints,
      );
    }

    final (unlocked, withStyles) = next._unlockStyles();
    return (
      withStyles,
      ProgressDelta(
        achievements: withStyles.achievements.difference(achievements).toList(),
        styles: [...seasonStyles, ...unlocked],
        hints: seasonHints,
        quests: quests,
      ),
    );
  }

  /// Предметы коллекции, условия которых выполнены, но ещё не открыты.
  /// Награды дня и турнира здесь не выдаются — у них свой порядок.
  (List<String>, Progress) _unlockStyles() {
    final add = <String>[];
    for (final it in kCollection) {
      if (it.isFree || styles.contains(it.id)) continue;
      final ok = switch (it.unlock) {
        // Сезонные — только заданием ивента или роликом.
        UnlockKind.free ||
        UnlockKind.daily ||
        UnlockKind.tournament ||
        UnlockKind.season ||
        UnlockKind.store ||
        UnlockKind.pack => false,
        UnlockKind.wins => wins >= it.count,
        UnlockKind.streak => bestStreak >= it.count,
        UnlockKind.beatMaster => stats(BotLevel.master).wins > 0,
        UnlockKind.puzzles => puzzlesSolved.length >= it.count,
        UnlockKind.tutorial => tutorialDone,
        UnlockKind.games => played >= it.count,
        UnlockKind.marsWins => marsWins >= it.count,
        UnlockKind.rating => rating >= it.count,
        UnlockKind.achievements => achievements.length >= it.count,
        UnlockKind.achievement => achievements.contains(it.param),
        UnlockKind.event => events.contains(it.param),
      };
      if (ok) add.add(it.id);
    }
    if (add.isEmpty) return (add, this);
    var p = copyWith(styles: {...styles, ...add});
    p = p._styleAchievements();
    // Достижения за стили могли дотянуть счёт достижений до условия.
    final (more, q) = p._unlockStyles();
    return ([...add, ...more], q);
  }

  /// Открыть всё, что уже заслужено (после обновления с новыми предметами).
  Progress syncUnlocks() => _unlockStyles().$2;

  /// «Три стиля» и «Все стили» — по доскам. Сезонные не считаются: их
  /// можно получить только в дни ивента.
  Progress _styleAchievements() {
    // Доски наборов тоже не в счёт: они платные.
    final boards = itemsOf(CollectionKind.board).where((b) => !b.isSeasonal && b.unlock != UnlockKind.pack).toList();
    final owned = boards.where((b) => owns(b.id)).length;
    final a = {...achievements};
    if (owned >= 3) a.add('styles_3');
    if (owned == boards.length) a.add('styles_all');
    return copyWith(achievements: a);
  }

  /// Открыть то, что стало доступно после события, и дописать это в дельту.
  (Progress, ProgressDelta) _withUnlocks(Progress before, ProgressDelta d) {
    final (unlocked, p) = _unlockStyles();
    if (unlocked.isEmpty) return (this, d);
    return (
      p,
      ProgressDelta(
        achievements: p.achievements.difference(before.achievements).toList(),
        styles: [...d.styles, ...unlocked],
        hints: d.hints,
        quests: d.quests,
      ),
    );
  }

  // ------------------------------------------------------------- прочее

  /// Открыть предмет коллекции роликом или наградой.
  (Progress, ProgressDelta) unlockStyle(String id) {
    if (styles.contains(id)) return (this, const ProgressDelta());
    final before = achievements;
    // Набор открывает и всё, что в него входит.
    final added = [id, ...?packById(id)?.items.where((i) => !styles.contains(i))];
    final p = copyWith(styles: {...styles, ...added})._styleAchievements();
    return p._withUnlocks(this, ProgressDelta(styles: added, achievements: p.achievements.difference(before).toList()));
  }

  /// Ещё один ролик к набору [id]; на [need]-м набор открывается. Если
  /// [need] уменьшили (удалённый конфиг), а роликов уже хватает — открывается
  /// сразу.
  (Progress, ProgressDelta) watchPackAd(String id, {int need = kPackAds}) {
    if (styles.contains(id)) return (this, const ProgressDelta());
    final n = (packAds[id] ?? 0) + 1;
    final p = copyWith(packAds: {...packAds, id: n});
    return n >= need ? p.unlockStyle(id) : (p, const ProgressDelta());
  }

  /// Можно ли забрать награду дня, и какой это будет день (1..7).
  ({bool available, int day}) daily(DateTime now) {
    final today = dayId(now);
    if (dailyLast == today) return (available: false, day: dailyStreak);
    // Часы переведены назад после получения награды «из будущего» — новой
    // награды нет, пока настоящая дата не догонит последнюю полученную.
    final last = dailyLast;
    if (last != null && today.compareTo(last) < 0) return (available: false, day: dailyStreak);
    final yesterday = dayId(now.subtract(const Duration(days: 1)));
    final continues = dailyLast == yesterday && dailyStreak < 7;
    return (available: true, day: continues ? dailyStreak + 1 : 1);
  }

  (Progress, ProgressDelta) claimDaily(DateTime now) {
    final d = daily(now);
    if (!d.available) return (this, const ProgressDelta());
    var p = copyWith(dailyStreak: d.day, dailyLast: dayId(now));
    var hintsAdd = kDailyHints[d.day - 1];
    final styleAdd = <String>[];
    final earned = <String>[];
    if (d.day == 7) {
      final rare = nextRewardItem(p.styles, UnlockKind.daily);
      if (rare != null) {
        hintsAdd = 0;
        styleAdd.add(rare.id);
        p = p.copyWith(styles: {...p.styles, rare.id})._styleAchievements();
      }
      if (!p.achievements.contains('daily_7')) {
        earned.add('daily_7');
        p = p.copyWith(achievements: {...p.achievements, 'daily_7'});
      }
    }
    p = p.copyWith(hints: p.hints + hintsAdd);
    return p._withUnlocks(this, ProgressDelta(hints: hintsAdd, styles: styleAdd, achievements: earned));
  }

  /// Забрать награду турнира.
  (Progress, ProgressDelta) claimTournament() {
    final t = tournament;
    if (t == null || !t.won || t.claimed) return (this, const ProgressDelta());
    var p = copyWith(
      tournament: Tournament(week: t.week, played: t.played, wins: t.wins, claimed: true),
    );
    final earned = <String>[];
    if (!p.achievements.contains('tournament')) {
      earned.add('tournament');
      p = p.copyWith(achievements: {...p.achievements, 'tournament'});
    }
    final styleAdd = <String>[];
    var hintsAdd = 0;
    // Награды турниров идут по порядку каталога: янтарная доска, потом салют.
    final prize = nextRewardItem(p.styles, UnlockKind.tournament);
    if (prize != null) {
      styleAdd.add(prize.id);
      p = p.copyWith(styles: {...p.styles, prize.id})._styleAchievements();
    } else {
      hintsAdd = 5;
      p = p.copyWith(hints: p.hints + 5);
    }
    return p._withUnlocks(this, ProgressDelta(achievements: earned, styles: styleAdd, hints: hintsAdd));
  }

  (Progress, ProgressDelta) solvePuzzle(String id) {
    if (puzzlesSolved.contains(id)) return (this, const ProgressDelta());
    final solved = {...puzzlesSolved, id};
    final earned = <String>[
      if (solved.length >= 10 && !achievements.contains('puzzles_10')) 'puzzles_10',
      if (solved.length >= 50 && !achievements.contains('puzzles_50')) 'puzzles_50',
    ];
    return copyWith(
      puzzlesSolved: solved,
      achievements: {...achievements, ...earned},
    )._withUnlocks(this, ProgressDelta(achievements: earned));
  }

  (Progress, ProgressDelta) completeTutorial() {
    if (tutorialDone) return (this, const ProgressDelta());
    final earned = achievements.contains('tutorial') ? <String>[] : ['tutorial'];
    return copyWith(
      tutorialDone: true,
      achievements: {...achievements, 'tutorial'},
      hints: hints + 3,
    )._withUnlocks(this, ProgressDelta(achievements: earned, hints: 3));
  }

  (Progress, ProgressDelta) useHint() => copyWith(hints: max(0, hints - 1)).markEvent(ProgressEvent.hint);

  /// Подсказка за досмотренный ролик, которую не удалось показать (ход успел
  /// смениться), — возвращается в запас, а не пропадает.
  (Progress, ProgressDelta) addHint() => (copyWith(hints: hints + 1), const ProgressDelta());

  /// Отметить событие для стикеров и открыть то, что оно даёт.
  (Progress, ProgressDelta) markEvent(String id) {
    if (events.contains(id)) return (this, const ProgressDelta());
    return copyWith(events: {...events, id})._withUnlocks(this, const ProgressDelta());
  }

  // --------------------------------------------------------- хранение

  Map<String, Object?> toJson() => {
    'v': 1,
    'byLevel': {for (final e in byLevel.entries) e.key.name: e.value.toJson()},
    'streak': streak,
    'bestStreak': bestStreak,
    'rating': rating,
    'achievements': achievements.toList(),
    'styles': styles.toList(),
    'hints': hints,
    'dailyStreak': dailyStreak,
    'dailyLast': dailyLast,
    'tournament': tournament?.toJson(),
    'puzzles': puzzlesSolved.toList(),
    'tutorial': tutorialDone,
    'events': events.toList(),
    if (seasons.isNotEmpty) 'seasons': seasons.values.map((s) => s.toJson()).toList(),
    if (packAds.isNotEmpty) 'packAds': packAds,
  };

  factory Progress.fromJson(Map<String, Object?> j, {DateTime? now}) {
    final by = <BotLevel, LevelStats>{};
    final raw = j['byLevel'];
    if (raw is Map) {
      for (final l in BotLevel.values) {
        if (raw[l.name] != null) by[l] = LevelStats.fromJson(raw[l.name]);
      }
    }
    Set<String> set(String k) => (j[k] is List) ? (j[k]! as List).whereType<String>().toSet() : <String>{};
    final styles = set('styles')..add('night');
    final legacy = SeasonProgress.fromJson(j['season']);
    final seasons = <String, SeasonProgress>{};
    if (legacy != null) seasons[legacy.key] = legacy;
    final savedSeasons = j['seasons'];
    if (savedSeasons is List) {
      for (final entry in savedSeasons) {
        final season = SeasonProgress.fromJson(entry);
        if (season != null) seasons[season.key] = season;
      }
    }
    return Progress(
      byLevel: by,
      streak: _int(j['streak']) ?? 0,
      bestStreak: _int(j['bestStreak']) ?? 0,
      rating: _num(j['rating']) ?? 1000,
      achievements: set('achievements'),
      styles: styles,
      hints: _int(j['hints']) ?? 3,
      dailyStreak: _int(j['dailyStreak']) ?? 0,
      dailyLast: _str(j['dailyLast']),
      tournament: j['tournament'] == null ? null : Tournament.fromJson(j['tournament'], weekId(now ?? DateTime.now())),
      puzzlesSolved: set('puzzles'),
      tutorialDone: _bool(j['tutorial']) ?? false,
      events: set('events'),
      seasons: seasons,
      packAds: {
        if (j['packAds'] is Map)
          for (final e in (j['packAds']! as Map).entries)
            if (e.key is String && _int(e.value) != null) e.key as String: _int(e.value)!,
      },
    );
  }
}

// Терпимое чтение сохранения: поле неожиданного типа даёт значение по
// умолчанию, а не обнуляет весь прогресс.
int? _int(Object? v) => v is num ? v.toInt() : (v is String ? int.tryParse(v) : null);
double? _num(Object? v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) : null);
bool? _bool(Object? v) => v is bool ? v : (v is num ? v != 0 : null);
String? _str(Object? v) => v is String ? v : null;
