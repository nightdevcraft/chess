import 'package:chess/features/board/board_theme.dart';
import 'package:chess/features/events/seasonal_events.dart';
import 'package:chess/features/progress/achievements.dart';
import 'package:chess/l10n/l10n.dart';

/// Разделы коллекции. Доска задаёт всю тему (поле, фишки, цвета интерфейса);
/// кубики, след хода и эффект победы надеваются поверх любой доски. Стикеры
/// ничего не меняют в игре — их собирают и отправляют друзьям.
enum CollectionKind { pack, board, pieces, trail, win, sticker }

/// Как открывается предмет. Любой предмет, кроме стартовых, можно открыть и
/// роликом с вознаграждением — навсегда.
enum UnlockKind {
  free,
  wins,
  streak,
  beatMaster,
  daily,
  tournament,
  puzzles,
  tutorial,
  games,
  marsWins,
  rating,
  achievements,

  /// Получено достижение [CollectionItem.param].
  achievement,

  /// Случилось событие [CollectionItem.param] (см. `Progress.events`).
  event,

  /// Задание сезонного ивента [CollectionItem.param] (`halloween`, `newyear`).
  season,

  /// Набор оформления: открывается роликами с вознаграждением
  /// ([kPackAds] штук, прогресс копится) — на всех платформах.
  store,

  /// Входит в набор [CollectionItem.param] — открывается вместе с ним.
  pack,
}

/// События для стикеров, которых нет среди достижений.
abstract final class ProgressEvent {
  /// Взята подсказка.
  static const String hint = 'hint';

  /// Сыграна партия вдвоём.
  static const String duo = 'duo';

  /// Открыта история бросков.
  static const String rollHistory = 'history';

  /// Выведена первая фишка.
  static const String bearOff = 'bearoff';

  /// Первое поражение.
  static const String loss = 'loss';

  /// Победа сразу после поражения.
  static const String rematch = 'rematch';
}

final class CollectionItem {
  const CollectionItem(this.id, this.kind, this.unlock, {this.count = 0, this.name, this.param});

  /// Доска — id темы (`amber`); остальное — с префиксом раздела
  /// (`pieces.romans`, `trail.magic`, `win.crown`).
  final String id;
  final CollectionKind kind;
  final UnlockKind unlock;
  final int count;

  /// Название (у досок — из темы; у стикеров — подпись).
  final Tr? name;

  /// Id достижения или события для [UnlockKind.achievement] и [UnlockKind.event].
  final String? param;

  bool get isFree => unlock == UnlockKind.free;

  /// Сезонный: открывается заданием ивента или роликом во время ивента.
  bool get isSeasonal => unlock == UnlockKind.season;

  /// Часть id без префикса раздела: `gold` для `dice.gold`.
  String get key => kind == CollectionKind.board ? id : id.substring(id.indexOf('.') + 1);
}

const List<CollectionItem> kCollection = [
  // Наборы: доска с оформлением всего приложения, армия, след и победа.
  CollectionItem('pack.rome', CollectionKind.pack, UnlockKind.store, name: Tr('Рим', 'Rome')),
  CollectionItem('pack.forest', CollectionKind.pack, UnlockKind.store, name: Tr('Лес', 'Forest')),

  // Доски.
  CollectionItem('night', CollectionKind.board, UnlockKind.free),
  CollectionItem('tiles', CollectionKind.board, UnlockKind.wins, count: 3),
  CollectionItem('sakura', CollectionKind.board, UnlockKind.games, count: 5),
  CollectionItem('courtyard', CollectionKind.board, UnlockKind.wins, count: 8),
  CollectionItem('marble', CollectionKind.board, UnlockKind.streak, count: 3),
  CollectionItem('malachite', CollectionKind.board, UnlockKind.wins, count: 12),
  CollectionItem('desert', CollectionKind.board, UnlockKind.games, count: 25),
  CollectionItem('walnut', CollectionKind.board, UnlockKind.beatMaster),
  CollectionItem('amber', CollectionKind.board, UnlockKind.tournament),
  CollectionItem('ocean', CollectionKind.board, UnlockKind.marsWins, count: 3),
  CollectionItem('ice', CollectionKind.board, UnlockKind.daily),
  CollectionItem('neon', CollectionKind.board, UnlockKind.rating, count: 1200),
  CollectionItem('forum', CollectionKind.board, UnlockKind.pack, param: 'pack.rome'),
  CollectionItem('forest', CollectionKind.board, UnlockKind.pack, param: 'pack.forest'),
  CollectionItem('halloween', CollectionKind.board, UnlockKind.season, param: 'halloween'),
  CollectionItem('winter', CollectionKind.board, UnlockKind.season, param: 'newyear'),

  // Фигуры: классические (кодом) и нарисованные армии (assets/armies).
  CollectionItem('pieces.classic', CollectionKind.pieces, UnlockKind.free, name: Tr('Классика', 'Classic')),
  CollectionItem('pieces.staunton', CollectionKind.pieces, UnlockKind.games, count: 10, name: Tr('Дерево', 'Wood')),
  CollectionItem('pieces.marble', CollectionKind.pieces, UnlockKind.puzzles, count: 10, name: Tr('Мрамор', 'Marble')),
  CollectionItem(
    'pieces.romans',
    CollectionKind.pieces,
    UnlockKind.pack,
    param: 'pack.rome',
    name: Tr('Римляне и варвары', 'Romans & Barbarians'),
  ),
  CollectionItem(
    'pieces.elves',
    CollectionKind.pieces,
    UnlockKind.pack,
    param: 'pack.forest',
    name: Tr('Эльфы и орки', 'Elves & Orcs'),
  ),

  // След хода.
  CollectionItem('trail.none', CollectionKind.trail, UnlockKind.free, name: Tr('Без следа', 'None')),
  CollectionItem(
    'trail.stardust',
    CollectionKind.trail,
    UnlockKind.wins,
    count: 15,
    name: Tr('Звёздная пыль', 'Stardust'),
  ),
  CollectionItem('trail.magic', CollectionKind.trail, UnlockKind.rating, count: 1100, name: Tr('Магия', 'Magic')),
  CollectionItem('trail.shadow', CollectionKind.trail, UnlockKind.games, count: 20, name: Tr('Тень', 'Shadow')),
  CollectionItem('trail.ink', CollectionKind.trail, UnlockKind.daily, name: Tr('Чернила', 'Ink')),
  CollectionItem('trail.flame', CollectionKind.trail, UnlockKind.wins, count: 30, name: Tr('Пламя', 'Flame')),
  CollectionItem('trail.ripple', CollectionKind.trail, UnlockKind.games, count: 50, name: Tr('Рябь', 'Ripples')),
  CollectionItem('trail.wind', CollectionKind.trail, UnlockKind.games, count: 100, name: Tr('Ветер', 'Wind')),
  CollectionItem(
    'trail.lightning',
    CollectionKind.trail,
    UnlockKind.rating,
    count: 1300,
    name: Tr('Молния', 'Lightning'),
  ),
  CollectionItem(
    'trail.bats',
    CollectionKind.trail,
    UnlockKind.season,
    param: 'halloween',
    name: Tr('Летучие мыши', 'Bats'),
  ),
  CollectionItem(
    'trail.snow',
    CollectionKind.trail,
    UnlockKind.season,
    param: 'newyear',
    name: Tr('Снежинки', 'Snowflakes'),
  ),

  // Эффект победы.
  CollectionItem('win.fall', CollectionKind.win, UnlockKind.free, name: Tr('Падение короля', 'Fallen king')),
  CollectionItem('win.starfall', CollectionKind.win, UnlockKind.wins, count: 5, name: Tr('Звездопад', 'Starfall')),
  CollectionItem('win.fireworks', CollectionKind.win, UnlockKind.tournament, count: 2, name: Tr('Салют', 'Fireworks')),
  CollectionItem('win.crown', CollectionKind.win, UnlockKind.wins, count: 25, name: Tr('Корона', 'Crown')),
  CollectionItem('win.triumph', CollectionKind.win, UnlockKind.pack, param: 'pack.rome', name: Tr('Триумф', 'Triumph')),
  CollectionItem('win.bloom', CollectionKind.win, UnlockKind.pack, param: 'pack.forest', name: Tr('Цветение', 'Bloom')),
  CollectionItem(
    'win.snowfall',
    CollectionKind.win,
    UnlockKind.season,
    param: 'newyear',
    name: Tr('Снегопад', 'Snowfall'),
  ),

  // Стикеры: только те, картинки которых есть в assets/stickers.
  ...kStickers,
];

/// Стикер: картинка `assets/stickers/<key>.webp` (512×512, как в Telegram).
String stickerAsset(CollectionItem i) => 'assets/stickers/${i.key}.webp';

/// Публичный пак в Telegram (`https://t.me/addstickers/…`). Пусто — пак ещё не
/// опубликован, и кнопки «Весь набор в Telegram» нет.
const String kStickerPackUrl = 'https://t.me/addstickers/shahmaty_nightdevcraft';

/// Паки стикеров наборов в Telegram; пусто — ещё не опубликован.
const Map<String, String> kPackStickerUrls = {
  'pack.rome': 'https://t.me/addstickers/shahmaty_rome_nightdevcraft',
  'pack.forest': 'https://t.me/addstickers/shahmaty_forest_nightdevcraft',
};

/// Стикер «Спать пора»: в его карточке — ссылка на Шумок (звуки для сна).
const String kBedtimeStickerId = 'sticker.13_bedtime';

/// Веб-адрес Шумка в RuStore. Если клиент RuStore стоит, ссылка откроется в нём.
const String kShumokUrl = 'https://www.rustore.ru/catalog/app/ru.nightdevcraft.shumok';

/// Шумок в App Store (`https://apps.apple.com/app/id…`). Пусто — ещё не
/// вышел: на iOS и macOS ссылки под стикером нет.
const String kShumokAppStoreUrl = '';

const List<CollectionItem> kStickers = [
  CollectionItem('sticker.01_hi', CollectionKind.sticker, UnlockKind.free, name: Tr('Привет!', 'Hi!')),
  CollectionItem(
    'sticker.02_cavalry',
    CollectionKind.sticker,
    UnlockKind.achievement,
    param: 'doubles_3',
    name: Tr('Кавалерист!', 'Cavalry!'),
  ),
  CollectionItem(
    'sticker.03_mate',
    CollectionKind.sticker,
    UnlockKind.achievement,
    param: 'first_mars',
    name: Tr('Мат!', 'Checkmate!'),
  ),
  CollectionItem(
    'sticker.04_thinking',
    CollectionKind.sticker,
    UnlockKind.event,
    param: ProgressEvent.hint,
    name: Tr('Думаю…', 'Thinking…'),
  ),
  CollectionItem(
    'sticker.05_your_move',
    CollectionKind.sticker,
    UnlockKind.event,
    param: ProgressEvent.duo,
    name: Tr('Твой ход!', 'Your move!'),
  ),
  CollectionItem(
    'sticker.06_close',
    CollectionKind.sticker,
    UnlockKind.achievement,
    param: 'comeback',
    name: Tr('Это было близко', 'That was close'),
  ),
  CollectionItem(
    'sticker.07_stalemate',
    CollectionKind.sticker,
    UnlockKind.achievement,
    param: 'last_roll_draw',
    name: Tr('Пат!', 'Stalemate!'),
  ),
  CollectionItem(
    'sticker.08_rematch',
    CollectionKind.sticker,
    UnlockKind.event,
    param: ProgressEvent.rematch,
    name: Tr('Реванш?', 'Rematch?'),
  ),
  CollectionItem('sticker.09_yay', CollectionKind.sticker, UnlockKind.wins, count: 10, name: Tr('Ура!', 'Yay!')),
  CollectionItem(
    'sticker.10_champion',
    CollectionKind.sticker,
    UnlockKind.achievement,
    param: 'tournament',
    name: Tr('Чемпион', 'Champion'),
  ),
  CollectionItem(
    'sticker.11_master',
    CollectionKind.sticker,
    UnlockKind.beatMaster,
    name: Tr('Мастер повержен', 'Master beaten'),
  ),
  CollectionItem(
    'sticker.12_streak',
    CollectionKind.sticker,
    UnlockKind.achievement,
    param: 'streak_7',
    name: Tr('Серия!', 'On a streak!'),
  ),
  CollectionItem(
    'sticker.13_bedtime',
    CollectionKind.sticker,
    UnlockKind.achievement,
    param: 'night_owl',
    name: Tr('Спать пора', 'Bedtime'),
  ),
  CollectionItem(
    'sticker.14_queen',
    CollectionKind.sticker,
    UnlockKind.event,
    param: ProgressEvent.bearOff,
    name: Tr('В ферзи!', 'Queen me!'),
  ),
  CollectionItem(
    'sticker.15_notation',
    CollectionKind.sticker,
    UnlockKind.event,
    param: ProgressEvent.rollHistory,
    name: Tr('Все ходы записаны', 'Every move counts'),
  ),
  CollectionItem(
    'sticker.16_oh_well',
    CollectionKind.sticker,
    UnlockKind.event,
    param: ProgressEvent.loss,
    name: Tr('Эх…', 'Oh well…'),
  ),
  CollectionItem(
    'sticker.17_calc',
    CollectionKind.sticker,
    UnlockKind.games,
    count: 50,
    name: Tr('Считаю варианты', 'Calculating'),
  ),
  CollectionItem(
    'sticker.18_luck',
    CollectionKind.sticker,
    UnlockKind.achievement,
    param: 'daily_7',
    name: Tr('Удачи!', 'Good luck!'),
  ),
  CollectionItem(
    'sticker.19_blitz',
    CollectionKind.sticker,
    UnlockKind.achievement,
    param: 'quick',
    name: Tr('Блиц!', 'Blitz!'),
  ),
  CollectionItem(
    'sticker.20_gg',
    CollectionKind.sticker,
    UnlockKind.games,
    count: 100,
    name: Tr('Спасибо за игру', 'GG'),
  ),
  // Сезонные: задания ивентов.
  CollectionItem(
    'sticker.21_boo',
    CollectionKind.sticker,
    UnlockKind.season,
    param: 'halloween',
    name: Tr('Бу!', 'Boo!'),
  ),
  CollectionItem(
    'sticker.22_pumpkin_mate',
    CollectionKind.sticker,
    UnlockKind.season,
    param: 'halloween',
    name: Tr('Тыквенный мат', 'Pumpkin Mate'),
  ),
  CollectionItem(
    'sticker.23_new_move',
    CollectionKind.sticker,
    UnlockKind.season,
    param: 'newyear',
    name: Tr('С Новым ходом!', 'Happy New Move!'),
  ),
  CollectionItem(
    'sticker.24_gift_queen',
    CollectionKind.sticker,
    UnlockKind.season,
    param: 'newyear',
    name: Tr('Ферзь в подарок', 'A queen for a gift'),
  ),
  // Наборы: герои армий, открываются вместе с набором.
  CollectionItem(
    'sticker.r1_ave',
    CollectionKind.sticker,
    UnlockKind.pack,
    param: 'pack.rome',
    name: Tr('Аве!', 'Ave!'),
  ),
  CollectionItem(
    'sticker.r2_verdict',
    CollectionKind.sticker,
    UnlockKind.pack,
    param: 'pack.rome',
    name: Tr('Вердикт', 'Verdict'),
  ),
  CollectionItem(
    'sticker.r3_defence',
    CollectionKind.sticker,
    UnlockKind.pack,
    param: 'pack.rome',
    name: Tr('В обороне', 'On defence'),
  ),
  CollectionItem(
    'sticker.r4_foresee',
    CollectionKind.sticker,
    UnlockKind.pack,
    param: 'pack.rome',
    name: Tr('Предвижу мат', 'I foresee mate'),
  ),
  CollectionItem(
    'sticker.r5_empress',
    CollectionKind.sticker,
    UnlockKind.pack,
    param: 'pack.rome',
    name: Tr('Сама себя коронует', 'Self-crowned'),
  ),
  CollectionItem(
    'sticker.r6_rage',
    CollectionKind.sticker,
    UnlockKind.pack,
    param: 'pack.rome',
    name: Tr('Где мой ферзь?!', 'Where\'s my queen?!'),
  ),
  CollectionItem(
    'sticker.r7_charge',
    CollectionKind.sticker,
    UnlockKind.pack,
    param: 'pack.rome',
    name: Tr('В атаку!', 'Charge!'),
  ),
  CollectionItem(
    'sticker.r8_truce',
    CollectionKind.sticker,
    UnlockKind.pack,
    param: 'pack.rome',
    name: Tr('Перемирие', 'Truce'),
  ),
  CollectionItem(
    'sticker.f1_bullseye',
    CollectionKind.sticker,
    UnlockKind.pack,
    param: 'pack.forest',
    name: Tr('В яблочко!', 'Bullseye!'),
  ),
  CollectionItem(
    'sticker.f2_spell',
    CollectionKind.sticker,
    UnlockKind.pack,
    param: 'pack.forest',
    name: Tr('Колдую', 'Casting'),
  ),
  CollectionItem(
    'sticker.f3_ponder',
    CollectionKind.sticker,
    UnlockKind.pack,
    param: 'pack.forest',
    name: Tr('Хм…', 'Hmm…'),
  ),
  CollectionItem(
    'sticker.f4_serene',
    CollectionKind.sticker,
    UnlockKind.pack,
    param: 'pack.forest',
    name: Tr('Невозмутима', 'Unbothered'),
  ),
  CollectionItem(
    'sticker.f5_roar',
    CollectionKind.sticker,
    UnlockKind.pack,
    param: 'pack.forest',
    name: Tr('Ррр, шах!', 'Grrr, check!'),
  ),
  CollectionItem(
    'sticker.f6_oops',
    CollectionKind.sticker,
    UnlockKind.pack,
    param: 'pack.forest',
    name: Tr('Упс', 'Oops'),
  ),
  CollectionItem(
    'sticker.f7_smash',
    CollectionKind.sticker,
    UnlockKind.pack,
    param: 'pack.forest',
    name: Tr('Крушить!', 'Smash!'),
  ),
  CollectionItem(
    'sticker.f8_respect',
    CollectionKind.sticker,
    UnlockKind.pack,
    param: 'pack.forest',
    name: Tr('С уважением', 'Respect'),
  ),
];

/// Стартовые предметы разделов — то, что выбрано по умолчанию.
const String kDefaultPieces = 'pieces.classic';
const String kDefaultTrail = 'trail.none';
const String kDefaultWin = 'win.fall';

final Map<String, CollectionItem> _byId = {for (final i in kCollection) i.id: i};

CollectionItem? collectionItem(String id) => _byId[id];

List<CollectionItem> itemsOf(CollectionKind kind) => [
  for (final i in kCollection)
    if (i.kind == kind) i,
];

/// Название предмета на языке [lang]; доски — из темы.
String collectionItemName(String id, Map<String, BoardTheme> themes, String lang) {
  final item = _byId[id];
  if (item?.name != null) return item!.name!.get(lang);
  return themes[id]?.displayName(lang) ?? id;
}

/// Следующая награда за [kind] (`daily`, `tournament`): первый не открытый
/// предмет этого вида в порядке каталога. Нет — наградой будут подсказки.
CollectionItem? nextRewardItem(Set<String> owned, UnlockKind kind) {
  for (final i in kCollection) {
    if (i.unlock == kind && !owned.contains(i.id)) return i;
  }
  return null;
}

/// Условие открытия — строкой для «Коллекции». [season] — идущий ивент.
String unlockText(AppLocalizations l, CollectionItem i, String lang, {Season? season}) => switch (i.unlock) {
  UnlockKind.free => l.collectionFree,
  UnlockKind.wins => l.collectionUnlockWins(i.count),
  UnlockKind.streak => l.collectionUnlockStreak(i.count),
  UnlockKind.beatMaster => l.collectionUnlockBeatMaster,
  UnlockKind.daily => l.collectionUnlockDaily,
  UnlockKind.tournament => i.count <= 1 ? l.collectionUnlockTournament : l.collectionUnlockTournaments(i.count),
  UnlockKind.puzzles => l.collectionUnlockPuzzles(i.count),
  UnlockKind.tutorial => l.collectionUnlockTutorial,
  UnlockKind.games => l.collectionUnlockGames(i.count),
  UnlockKind.marsWins => l.collectionUnlockMars(i.count),
  UnlockKind.rating => l.collectionUnlockRating(i.count),
  UnlockKind.achievements => l.collectionUnlockAchievements(i.count),
  UnlockKind.achievement => switch (achievementById(i.param ?? '')) {
    // Секретное достижение не выдаём и через стикер.
    final a? when a.secret => l.collectionUnlockSecret,
    final a? => l.collectionUnlockAchievement(a.title.get(lang)),
    null => i.param ?? '',
  },
  UnlockKind.event => switch (i.param) {
    ProgressEvent.hint => l.collectionEventHint,
    ProgressEvent.duo => l.collectionEventDuo,
    ProgressEvent.rollHistory => l.collectionEventHistory,
    ProgressEvent.bearOff => l.collectionEventBearOff,
    ProgressEvent.loss => l.collectionEventLoss,
    ProgressEvent.rematch => l.collectionEventRematch,
    _ => i.param ?? '',
  },
  UnlockKind.season => seasonUnlockText(i.id, i.param ?? '', season?.event.id == i.param, lang),
  UnlockKind.store => l.collectionUnlockStore,
  UnlockKind.pack => l.collectionUnlockPack(packById(i.param ?? '')?.name.get(lang) ?? ''),
};

/// Набор оформления: что он ставит одним нажатием. Доска несёт оформление
/// всего приложения (фон, цвета, шрифт заголовков), армия — фигуры, бой и
/// звуки; след и победу набор выставляет, но их можно сменить отдельно.
final class StylePack {
  const StylePack({
    required this.id,
    required this.name,
    required this.board,
    required this.pieces,
    required this.trail,
    required this.win,
    required this.includes,
  });

  final String id;
  final Tr name;
  final String board;
  final String pieces;
  final String trail;
  final String win;

  /// Что входит — строками для диалога набора.
  final List<Tr> includes;

  /// Предметы, которые открывает набор: доска, армия, победа и стикеры.
  List<String> get items => [
    board,
    pieces,
    win,
    for (final s in kStickers)
      if (s.unlock == UnlockKind.pack && s.param == id) s.id,
  ];
}

/// Режим «для своих» (10 нажатий на «Версию»): в релизе включается, только
/// пока в удалённом конфиге `"app": {"secretTaps": true}`. Включил у себя —
/// верни `false`: у включивших режим останется, новым не откроется.
bool secretTapsAllowed(Map<String, Object?> app) => app['secretTaps'] == true;

/// `"app": {"secretReset": true}` — выключить режим «для своих» у всех.
bool secretReset(Map<String, Object?> app) => app['secretReset'] == true;

/// Бесплатных откатов хода за партию против компьютера; дальше — за ролик.
/// Удалённый конфиг: `"app": {"freeTakeBacks": 3}` (см. [freeTakeBacks]).
const int kFreeTakeBacks = 3;

int freeTakeBacks(Map<String, Object?> app) {
  final v = app['freeTakeBacks'];
  return v is int && v >= 0 && v <= 50 ? v : kFreeTakeBacks;
}

/// Роликов на один набор по умолчанию; удалённый конфиг может поменять:
/// `"app": {"packAds": 6}` (см. [packAdsNeeded]).
const int kPackAds = 6;

/// Сколько роликов нужно на набор: из удалённого конфига (`app.packAds`,
/// 1..20), иначе [kPackAds].
int packAdsNeeded(Map<String, Object?> app) {
  final v = app['packAds'];
  return v is int && v >= 1 && v <= 20 ? v : kPackAds;
}

const List<StylePack> kPacks = [
  StylePack(
    id: 'pack.rome',
    name: Tr('Рим', 'Rome'),
    board: 'forum',
    pieces: 'pieces.romans',
    trail: 'trail.stardust',
    win: 'win.triumph',
    includes: [
      Tr('12 персонажей: 6 римлян и 6 варваров', '12 characters: 6 Romans and 6 barbarians'),
      Tr('Доска «Форум» и фон с Колизеем', 'The Forum board and a Colosseum backdrop'),
      Tr('Оформление всего приложения и шрифт', 'Styling of the whole app and its own font'),
      Tr('Бой при взятии', 'Battle on every capture'),
      Tr('Победа «Триумф»: лавровый венок и лепестки роз', 'Triumph victory: laurel wreath and rose petals'),
      Tr('След хода «Звёздная пыль»', 'Stardust move trail'),
      Tr('8 стикеров с героями набора', '8 stickers with the heroes of the pack'),
    ],
  ),
  StylePack(
    id: 'pack.forest',
    name: Tr('Лес', 'Forest'),
    board: 'forest',
    pieces: 'pieces.elves',
    trail: 'trail.magic',
    win: 'win.bloom',
    includes: [
      Tr('12 персонажей: 6 эльфов и 6 орков', '12 characters: 6 elves and 6 orcs'),
      Tr('Доска «Лесная поляна» и фон с туманным лесом', 'The Forest glade board and a misty forest backdrop'),
      Tr('Оформление всего приложения и шрифт', 'Styling of the whole app and its own font'),
      Tr('Бой при взятии', 'Battle on every capture'),
      Tr('Победа «Цветение»: лозы и цветы', 'Bloom victory: vines and flowers'),
      Tr('След хода «Магия»', 'Magic move trail'),
      Tr('8 стикеров с героями набора', '8 stickers with the heroes of the pack'),
    ],
  ),
];

/// Предметы раздела [kind], которые видны в «Коллекции»: доски, армии и
/// победы наборов — только когда набор открыт, до этого они в «Наборах».
List<CollectionItem> visibleItems(CollectionKind kind, Set<String> owned) => [
  for (final i in itemsOf(kind))
    if (i.unlock != UnlockKind.pack || owned.contains(i.id)) i,
];

StylePack? packById(String id) {
  for (final p in kPacks) {
    if (p.id == id) return p;
  }
  return null;
}

/// Награды за дни подряд: подсказки, на седьмой день — редкий предмет
/// коллекции (когда все редкие открыты — пять подсказок).
const List<int> kDailyHints = [1, 1, 2, 2, 3, 3, 5];
