import 'package:chess/l10n/l10n.dart';

/// Сезонные ивенты: Хэллоуин, Новый год. Окна дат зашиты в сборку, чтобы
/// каждый праздник не требовал отдельного релиза; удалённый конфиг может
/// сдвинуть окно или выключить ивент (`app.events`, см. [activeSeason]).
///
/// Во время ивента идут задания; за каждое — сезонный предмет коллекции.
/// Полученное остаётся навсегда, не полученное возвращается в следующем
/// сезоне. Роликом сезонный предмет открывается только во время ивента.

/// Что считает задание. Считаются только партии против компьютера.
/// [all] — выполнены все остальные задания ивента (ставится последним).
enum QuestKind { games, wins, mateWins, all }

final class EventQuest {
  const EventQuest(this.id, this.kind, this.count, this.reward);

  /// Уникален среди всех ивентов: `h.mate`, `ny.wins15`.
  final String id;
  final QuestKind kind;
  final int count;

  /// Id предмета коллекции. Уже открыт (в прошлом сезоне или роликом) —
  /// вместо него [kQuestRepeatHints] подсказок.
  final String reward;
}

/// Подсказки за задание, предмет которого уже есть.
const int kQuestRepeatHints = 3;

final class SeasonalEvent {
  const SeasonalEvent({
    required this.id,
    required this.title,
    required this.blurb,
    required this.sticker,
    required this.start,
    required this.end,
    required this.quests,
  });

  final String id;
  final Tr title;
  final Tr blurb;
  /// Стикер-лицо ивента: на карточке и в заголовке окна. Свои картинки, а
  /// не эмодзи — эмодзи на разных телефонах выглядят по-разному.
  final String sticker;

  /// (месяц, день) первого и последнего дня включительно. Окно может
  /// переходить через Новый год.
  final (int, int) start;
  final (int, int) end;
  final List<EventQuest> quests;
}

/// Ивент в конкретном году: `halloween-2026`.
final class Season {
  const Season(this.event, this.from, this.until);

  final SeasonalEvent event;

  /// Полночь первого дня.
  final DateTime from;

  /// Полночь дня после последнего.
  final DateTime until;

  String get key => '${event.id}-${from.year}';

  bool contains(DateTime t) => !t.isBefore(from) && t.isBefore(until);

  /// Сколько дней осталось, считая сегодняшний: в последний день — 1.
  int daysLeft(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    return (until.difference(today).inHours / 24).round();
  }

  @override
  bool operator ==(Object other) => other is Season && other.key == key && other.until == until;

  @override
  int get hashCode => Object.hash(key, until);
}

const List<SeasonalEvent> kEvents = [
  SeasonalEvent(
    id: 'halloween',
    title: Tr('Хэллоуин', 'Halloween'),
    blurb: Tr(
      'Тыквенная ночь в Шахматах: задания, за них — праздничная доска, след хода и стикеры.',
      'Pumpkin night: complete quests to earn a festive board, a move trail and stickers.',
    ),
    sticker: 'sticker.21_boo',
    start: (10, 24),
    end: (11, 9),
    quests: [
      EventQuest('h.first', QuestKind.games, 1, 'sticker.21_boo'),
      EventQuest('h.mate', QuestKind.mateWins, 1, 'trail.bats'),
      EventQuest('h.wins', QuestKind.wins, 10, 'halloween'),
      EventQuest('h.all', QuestKind.all, 0, 'sticker.22_pumpkin_mate'),
    ],
  ),
  SeasonalEvent(
    id: 'newyear',
    title: Tr('Новый год', 'New Year'),
    blurb: Tr(
      'Праздничные задания: новогодняя доска, снежинки, снегопад победы и стикеры.',
      'Holiday quests: a New Year board, snowflakes, a snowfall victory and stickers.',
    ),
    sticker: 'sticker.23_new_move',
    start: (12, 20),
    end: (1, 10),
    quests: [
      EventQuest('ny.first', QuestKind.games, 1, 'sticker.23_new_move'),
      EventQuest('ny.games', QuestKind.games, 5, 'trail.snow'),
      EventQuest('ny.mate', QuestKind.mateWins, 2, 'win.snowfall'),
      EventQuest('ny.wins15', QuestKind.wins, 15, 'winter'),
      EventQuest('ny.all', QuestKind.all, 0, 'sticker.24_gift_queen'),
    ],
  ),
];

/// Сезоны, которые в этот раз не проводятся (`<ивент>-<год>`): приложение
/// выходит под конец Хэллоуина-2026 — ивент на пару дней только запутает.
/// Удалённый конфиг с явными датами (`from`/`to`) всё равно включает ивент,
/// дев-переключатель ивента в настройках — тоже. Тесты очищают набор.
Set<String> skippedSeasons = {'halloween-2026'};

/// Часы ивентов: в эталонных тестах подменяются на дату вне ивентов.
DateTime Function() eventClock = DateTime.now;

SeasonalEvent? eventById(String id) {
  for (final e in kEvents) {
    if (e.id == id) return e;
  }
  return null;
}

/// Задание, наградой за которое служит предмет [itemId].
EventQuest? questForReward(String itemId) {
  for (final e in kEvents) {
    for (final q in e.quests) {
      if (q.reward == itemId) return q;
    }
  }
  return null;
}

/// Идущий сейчас ивент или `null`.
///
/// [remote] — раздел `app` удалённого конфига. В нём `events` может
/// переопределить окно или выключить ивент:
/// ```json
/// "events": {
///   "halloween": {"from": "2026-10-24", "to": "2026-11-09"},
///   "newyear": {"off": true}
/// }
/// ```
/// `to` — последний день включительно.
Season? activeSeason(DateTime now, [Map<String, Object?> remote = const {}]) {
  final raw = remote['events'];
  final overrides = raw is Map ? raw : const {};
  for (final e in kEvents) {
    final o = overrides[e.id];
    if (o is Map) {
      if (o['off'] == true) continue;
      final from = _date(o['from']);
      final to = _date(o['to']);
      if (from != null && to != null && !to.isBefore(from)) {
        final s = Season(e, from, DateTime(to.year, to.month, to.day + 1));
        if (s.contains(now)) return s;
        continue;
      }
    }
    // Окно этого года и прошлого: новогоднее, начатое в декабре, идёт и в январе.
    for (final y in [now.year - 1, now.year]) {
      final from = DateTime(y, e.start.$1, e.start.$2);
      final crosses = (e.end.$1, e.end.$2).compareTo(e.start) < 0;
      final endYear = crosses ? y + 1 : y;
      final s = Season(e, from, DateTime(endYear, e.end.$1, e.end.$2 + 1));
      if (s.contains(now) && !skippedSeasons.contains(s.key)) return s;
    }
  }
  return null;
}

DateTime? _date(Object? v) {
  if (v is! String) return null;
  final d = DateTime.tryParse(v);
  return d == null ? null : DateTime(d.year, d.month, d.day);
}

extension on (int, int) {
  int compareTo((int, int) o) => $1 != o.$1 ? $1 - o.$1 : $2 - o.$2;
}

// ------------------------------------------------------------- тексты

/// Русское множественное число: 1 партия, 2 партии, 5 партий.
String ruPlural(int n, String one, String few, String many) {
  final m10 = n % 10, m100 = n % 100;
  if (m10 == 1 && m100 != 11) return one;
  if (m10 >= 2 && m10 <= 4 && (m100 < 12 || m100 > 14)) return few;
  return many;
}

/// Текст задания: «Выиграйте 10 партий».
String questText(EventQuest q, String lang) {
  final n = q.count;
  if (lang == 'en') {
    return switch (q.kind) {
      QuestKind.games => n == 1 ? 'Play a game' : 'Play $n games',
      QuestKind.wins => n == 1 ? 'Win a game' : 'Win $n games',
      QuestKind.mateWins => n == 1 ? 'Win by checkmate' : 'Win by checkmate $n times',
      QuestKind.all => 'Complete all event quests',
    };
  }
  return switch (q.kind) {
    QuestKind.games => n == 1 ? 'Сыграйте партию' : 'Сыграйте $n ${ruPlural(n, 'партию', 'партии', 'партий')}',
    QuestKind.wins => n == 1 ? 'Выиграйте партию' : 'Выиграйте $n ${ruPlural(n, 'партию', 'партии', 'партий')}',
    QuestKind.mateWins => n == 1 ? 'Поставьте мат' : 'Поставьте мат $n ${ruPlural(n, 'раз', 'раза', 'раз')}',
    QuestKind.all => 'Выполните все задания ивента',
  };
}

/// «Ещё 5 дней» / «Последний день».
String daysLeftText(int days, String lang) {
  if (lang == 'en') return days <= 1 ? 'Last day' : '$days days left';
  if (days <= 1) return 'Последний день';
  return '${ruPlural(days, 'Остался', 'Осталось', 'Осталось')} $days ${ruPlural(days, 'день', 'дня', 'дней')}';
}

/// Условие сезонного предмета для «Коллекции».
/// Во время ивента — само задание, вне его — когда предмет вернётся.
String seasonUnlockText(String itemId, String eventId, bool active, String lang) {
  final title = eventById(eventId)?.title.get(lang) ?? eventId;
  final q = questForReward(itemId);
  if (active && q != null) return '$title · ${questText(q, lang)}';
  return lang == 'en' ? 'Returns for $title' : 'Вернётся на $title';
}

/// Строки карточки и окна ивента.
abstract final class EventTexts {
  static const Tr quests = Tr('Задания', 'Quests');
  static const Tr reward = Tr('Награда', 'Reward');
  static const Tr board = Tr('Доска', 'Board');
  static const Tr gotIt = Tr('Понятно', 'Got it');
  static const Tr unavailable = Tr('Событие сейчас недоступно.', 'This event is currently unavailable.');
  static const Tr allDone = Tr('Все задания выполнены!', 'All quests complete!');
  static const Tr note = Tr(
    'Считаются партии против компьютера. Не успели — предмет вернётся в следующем сезоне.',
    'Games against the computer count. Missed something? It returns next season.',
  );
  static Tr hints(int n) => Tr('$n ${ruPlural(n, 'подсказка', 'подсказки', 'подсказок')}', '$n hints');
  static String progress(int done, int total, String lang) =>
      lang == 'en' ? 'Quests: $done of $total' : 'Задания: $done из $total';
}
