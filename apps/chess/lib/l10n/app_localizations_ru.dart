// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get appName => 'Шахматы';

  @override
  String get collectionTitle => 'Коллекция';

  @override
  String get collectionTabBoards => 'Доски';

  @override
  String get collectionTabPieces => 'Фигуры';

  @override
  String get collectionTabTrails => 'След хода';

  @override
  String get collectionTabWin => 'Победа';

  @override
  String collectionOwned(int owned, int total) {
    return 'Открыто $owned из $total';
  }

  @override
  String get collectionSelected => 'Выбрано';

  @override
  String get collectionUnlocked => 'Открыто';

  @override
  String get collectionWatch => 'За ролик';

  @override
  String get adLoading => 'Загружаем…';

  @override
  String get collectionAdFailed => 'Ролик не загрузился. Попробуйте позже.';

  @override
  String get collectionFree => 'Открыто сразу';

  @override
  String collectionUnlockWins(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count победы',
      many: '$count побед',
      few: '$count победы',
      one: '$count победа',
    );
    return '$_temp0';
  }

  @override
  String collectionUnlockStreak(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Серия из $count побед',
      one: 'Серия из $count победы',
    );
    return '$_temp0';
  }

  @override
  String get collectionUnlockBeatMaster => 'Победа над «Мастером»';

  @override
  String get collectionUnlockDaily => 'Награда 7-го дня';

  @override
  String get collectionUnlockTournament => 'Победа в турнире недели';

  @override
  String collectionUnlockTournaments(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count победы в турнирах недели',
      many: '$count побед в турнирах недели',
      few: '$count победы в турнирах недели',
      one: '$count победа в турнире недели',
    );
    return '$_temp0';
  }

  @override
  String collectionUnlockPuzzles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count решённой задачи',
      many: '$count решённых задач',
      few: '$count решённые задачи',
      one: '$count решённая задача',
    );
    return '$_temp0';
  }

  @override
  String get collectionUnlockTutorial => 'Пройти обучение';

  @override
  String collectionUnlockGames(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count сыгранной партии',
      many: '$count сыгранных партий',
      few: '$count сыгранные партии',
      one: '$count сыгранная партия',
    );
    return '$_temp0';
  }

  @override
  String collectionUnlockMars(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count победы матом',
      many: '$count побед матом',
      few: '$count победы матом',
      one: '$count победа матом',
    );
    return '$_temp0';
  }

  @override
  String collectionUnlockRating(int count) {
    return 'Рейтинг $count';
  }

  @override
  String collectionUnlockAchievements(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count достижения',
      many: '$count достижений',
      few: '$count достижения',
      one: '$count достижение',
    );
    return '$_temp0';
  }

  @override
  String get dailyTitle => 'Награда дня';

  @override
  String dailyRare(String name) {
    return 'Седьмой день — редкая награда: «$name»!';
  }

  @override
  String dailyHints(int day, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count подсказки',
      many: '+$count подсказок',
      few: '+$count подсказки',
      one: '+$count подсказка',
    );
    return 'День $day: $_temp0';
  }

  @override
  String get dailyNote =>
      'Заходите каждый день. Если пропустить день, неделя начнётся заново.';

  @override
  String get dailyClaim => 'Забрать';

  @override
  String get boardOffHere => 'Вывести сюда';

  @override
  String get boardOff => 'Вывести';

  @override
  String get collectionTabStickers => 'Стикеры';

  @override
  String collectionUnlockAchievement(String name) {
    return 'Достижение «$name»';
  }

  @override
  String get collectionUnlockSecret => 'Секретное условие';

  @override
  String get collectionEventHint => 'Возьмите подсказку';

  @override
  String get collectionEventDuo => 'Сыграйте партию вдвоём';

  @override
  String get collectionEventHistory => 'Откройте список ходов партии';

  @override
  String get collectionEventBearOff => 'Проведите пешку в ферзи';

  @override
  String get collectionEventLoss => 'Первое поражение';

  @override
  String get collectionEventRematch => 'Отыграйтесь после поражения';

  @override
  String get stickersAbout =>
      'Открытые стикеры можно отправлять друзьям. Соберите все, и откроется весь набор для Telegram.';

  @override
  String get stickersShare => 'Поделиться';

  @override
  String get stickersWholePack => 'Весь набор в Telegram';

  @override
  String get stickersShumokText =>
      'Не спится? В Шумке есть дождь, море и белый шум, чтобы уснуть.';

  @override
  String get stickersShumokOpen => 'Шумок в RuStore';

  @override
  String gameNewSticker(String name) {
    return 'Новый стикер: «$name»';
  }

  @override
  String get stickersCardFooter => 'Шахматы · NightDevCraft';

  @override
  String stickersShareText(String name, String link) {
    return 'Новый стикер в моей коллекции: «$name». Сыграем в шахматы? $link';
  }

  @override
  String get stickersShareFailed =>
      'Не получилось поделиться. Попробуйте ещё раз.';

  @override
  String get tutorialTitle => 'Обучение';

  @override
  String get tutorialPractice => 'Практика с «Новичком»';

  @override
  String get tutorialPracticeNote =>
      'В практике подсказка покажет лучший ход. Пройдёте все уроки и получите три подсказки в подарок.';

  @override
  String tutorialHintLine(String hint) {
    return 'Подсказка: $hint';
  }

  @override
  String get tutorialNextLesson => 'Следующий урок';

  @override
  String get tutorialDone => 'Готово';

  @override
  String get tutorialHint => 'Подсказка';

  @override
  String get tutorialNext => 'Далее';

  @override
  String get tutorialRetry => 'Заново';

  @override
  String get puzzlesTitle => 'Задачи';

  @override
  String get puzzlesWhiteToMove => 'Ход белых. Найдите лучший ход.';

  @override
  String get puzzlesBlackToMove => 'Ход чёрных. Найдите лучший ход.';

  @override
  String get puzzlesGood => 'Верно! Соперник отвечает — продолжайте.';

  @override
  String get puzzlesShow => 'Показать ответ';

  @override
  String get puzzlesThemeMate1 => 'Мат в 1 ход';

  @override
  String get puzzlesThemeMate2 => 'Мат в 2 хода';

  @override
  String get puzzlesThemeMate3 => 'Мат в 3 хода';

  @override
  String get puzzlesThemeMaterial => 'Выигрыш материала';

  @override
  String get puzzlesEmpty =>
      'Задачи не загрузились. Попробуйте перезапустить приложение.';

  @override
  String get puzzlesSolved => 'Верно! Задача решена.';

  @override
  String get puzzlesWrong => 'Есть ход сильнее — он показан стрелкой.';

  @override
  String puzzlesPuzzleN(int number) {
    return 'Задача $number';
  }

  @override
  String puzzlesCounter(int index, int total) {
    return '$index из $total';
  }

  @override
  String get puzzlesNext => 'Следующая';

  @override
  String get puzzlesRetry => 'Ещё раз';

  @override
  String get puzzlesSkip => 'Дальше';

  @override
  String get gameLevelNovice => 'Новичок';

  @override
  String get gameLevelAmateur => 'Любитель';

  @override
  String get gameLevelMaster => 'Мастер';

  @override
  String get gameSideWhite => 'Белые';

  @override
  String get gameSideBlack => 'Чёрные';

  @override
  String get gameTurnWhite => 'Ход белых';

  @override
  String get gameTurnBlack => 'Ход чёрных';

  @override
  String get gameNoticeLastRoll => 'Право последнего броска';

  @override
  String get gameNoticeNoMovesPass => 'Ходов нет — пропуск';

  @override
  String get gameNoticeCannotMove => 'Этой фигурой сейчас не сходить';

  @override
  String get gameNoticeOpponentNoMoves => 'У соперника нет ходов';

  @override
  String get gameNoticeOpponentLastRoll => 'Соперник делает последний бросок';

  @override
  String get gameHintsOutTitle => 'Подсказки закончились';

  @override
  String get gameHintsOutText => 'Посмотреть ролик и получить подсказку?';

  @override
  String get gameVideoFailed => 'Ролик не загрузился. Попробуйте позже.';

  @override
  String get gameNo => 'Нет';

  @override
  String get gameWatch => 'Смотреть';

  @override
  String get gameRollHistory => 'История бросков';

  @override
  String gameTempo(String speed) {
    return 'Темп: $speed';
  }

  @override
  String get gameResign => 'Сдаться';

  @override
  String get gameResignTitle => 'Сдаться?';

  @override
  String gameResignDuo(String side) {
    return '$side сдаются, победа достаётся сопернику.';
  }

  @override
  String get gameResignText => 'Партия засчитается как поражение.';

  @override
  String get gameKeepPlaying => 'Играть дальше';

  @override
  String get gameAbandonTitle => 'Начать новую партию?';

  @override
  String get gameAbandonText =>
      'Незаконченная партия будет засчитана как поражение.';

  @override
  String get gameAbandonDuoText => 'Незаконченная партия вдвоём будет удалена.';

  @override
  String get gameAbandonConfirm => 'Начать новую';

  @override
  String get gameAbandonCancel => 'Отмена';

  @override
  String get gameToMenu => 'В меню';

  @override
  String get gameClassicPieces => 'Классические фигуры';

  @override
  String get gameMatchMenu => 'Меню партии';

  @override
  String gameNameShort(String name) {
    return '$name · короткие';
  }

  @override
  String get gameYou => 'Вы';

  @override
  String get gameMovePlayed => 'Ход сделан. Нажмите «Готово» или отмените';

  @override
  String get gamePickPoint => 'Выберите пункт';

  @override
  String get gameOpponentMoving => 'Соперник ходит…';

  @override
  String get gameRoll => 'Бросить';

  @override
  String get gameUndo => 'Отменить';

  @override
  String get gameHint => 'Подсказка';

  @override
  String gameHintDotCount(int count) {
    return 'Подсказка · $count';
  }

  @override
  String gameHintCount(int count) {
    return 'Подсказка $count';
  }

  @override
  String get gameDone => 'Готово';

  @override
  String get gameOpeningTitle => 'Розыгрыш первого хода';

  @override
  String get gameYouFirst => 'Вы играете белыми и ходите первым';

  @override
  String get gameOpponentFirst => 'Соперник играет белыми и ходит первым';

  @override
  String get gameDraw => 'Ничья';

  @override
  String gameSideWon(String side) {
    return '$side победили!';
  }

  @override
  String get gameWin => 'Победа!';

  @override
  String get gameLoss => 'Поражение';

  @override
  String get gameDrawNote => 'Очки поровну';

  @override
  String gamePoints(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count очка',
      many: '$count очков',
      few: '$count очка',
      one: '$count очко',
    );
    return '$_temp0';
  }

  @override
  String gameWinStreak(int count) {
    return 'Серия побед: $count';
  }

  @override
  String gameTournamentProgress(int wins, int played, int need) {
    return 'Турнир недели: $wins из $played (нужно $need)';
  }

  @override
  String get gameNextGame => 'Следующая партия';

  @override
  String get gameAnotherGame => 'Ещё партия';

  @override
  String gameVariantMove(String variant, int number) {
    return '$variant · ход $number';
  }

  @override
  String get gameStatusMoving => 'ходит…';

  @override
  String get gameStatusYourTurn => 'ваш ход';

  @override
  String get gameRecentRolls => 'ПОСЛЕДНИЕ БРОСКИ';

  @override
  String gameBorneOff(int count) {
    return 'выведено $count из 15';
  }

  @override
  String get gameLeftToPlay => 'Осталось сыграть';

  @override
  String get gameWaiting => 'ждут хода';

  @override
  String get gameOpeningReroll => 'Бросаем ещё раз…';

  @override
  String get gameOpeningTie => 'Поровну — перебрасываем';

  @override
  String get gameOpeningStart => 'Начать партию';

  @override
  String get menuTitle => 'Шахматы';

  @override
  String get menuSubtitle => 'с компьютером и вдвоём · без интернета';

  @override
  String get menuSettings => 'Настройки';

  @override
  String get menuFirstTimeTitle => 'Впервые в шахматах?';

  @override
  String get menuFirstTimeBody => 'Обучение на 5 минут, с заданиями на доске';

  @override
  String get menuContinueGame => 'Продолжить партию';

  @override
  String get menuNewGame => 'Новая партия';

  @override
  String get menuPlay => 'Играть';

  @override
  String get menuContinueDuo => 'Продолжить партию вдвоём';

  @override
  String get menuTutorial => 'Обучение';

  @override
  String get menuTutorialDone => 'Пройдено';

  @override
  String menuTutorialLessons(int count) {
    return 'Уроков: $count';
  }

  @override
  String get menuPuzzles => 'Задачи';

  @override
  String menuPuzzlesSolved(int count) {
    return 'Решено: $count';
  }

  @override
  String get menuTournament => 'Турнир недели';

  @override
  String get menuStyles => 'Коллекция';

  @override
  String menuStylesCount(int owned, int total) {
    return '$owned из $total';
  }

  @override
  String get menuStats => 'Статистика';

  @override
  String menuRating(int rating) {
    return 'Рейтинг $rating';
  }

  @override
  String get menuRules => 'Правила';

  @override
  String get menuRulesSubtitle => 'И словарь терминов';

  @override
  String menuDailyWaiting(int day) {
    return 'Награда дня $day из 7 ждёт';
  }

  @override
  String get menuTipOfDay => 'Совет дня';

  @override
  String get menuTournamentNewWeek => 'Новая неделя';

  @override
  String get menuTournamentWon => 'Выигран';

  @override
  String get menuTournamentClaim => 'Заберите приз';

  @override
  String get menuTournamentFailed => 'Не удалось';

  @override
  String menuTournamentProgress(int wins, int played) {
    return '$wins из $played';
  }

  @override
  String get menuLevelNovice => 'Новичок';

  @override
  String get menuLevelAmateur => 'Любитель';

  @override
  String get menuLevelMaster => 'Мастер';

  @override
  String get menuLevelNoviceAbout => 'Часто ошибается. Для первых партий.';

  @override
  String get menuLevelAmateurAbout => 'Видит простые угрозы. Играет крепко.';

  @override
  String get menuLevelMasterAbout =>
      'Играет как сильный разрядник. Поблажек не даёт.';

  @override
  String get menuModeLong => 'Длинные';

  @override
  String get menuModeShort => 'Короткие';

  @override
  String get menuDuo => 'Вдвоём';

  @override
  String get menuDuoAbout => 'На одном устройстве, по очереди. Без рейтинга.';

  @override
  String get playTitle => 'Играть';

  @override
  String get playSubtitle => 'С компьютером или вдвоём, без интернета';

  @override
  String get playRating => 'Рейтинг';

  @override
  String get playStreak => 'Серия';

  @override
  String get playStart => 'Начать партию';

  @override
  String get playDuoFirstMove =>
      'Белые ходят первыми. Договоритесь, кто играет белыми';

  @override
  String get playFirstMove => 'Белые ходят первыми';

  @override
  String get playSavedHeader => 'НЕЗАКОНЧЕННАЯ ПАРТИЯ';

  @override
  String playSavedMove(int n) {
    return 'ход $n';
  }

  @override
  String get playSavedLong => 'длинные';

  @override
  String get playSavedShort => 'короткие';

  @override
  String get playContinue => 'Продолжить';

  @override
  String playDailyTitle(int day) {
    return 'Награда дня · $day из 7';
  }

  @override
  String get playDailyClaimed => 'Награда дня получена';

  @override
  String get playDailyClaim => 'Забрать';

  @override
  String get navPlay => 'Играть';

  @override
  String get navTutorial => 'Обучение';

  @override
  String get navPuzzles => 'Задачи';

  @override
  String get navTournament => 'Турнир недели';

  @override
  String get navStyles => 'Коллекция';

  @override
  String get navStats => 'Статистика';

  @override
  String get navRules => 'Правила';

  @override
  String get navSettings => 'Настройки';

  @override
  String get navBackToMenu => 'В меню';

  @override
  String navToastAchievement(String name) {
    return 'Достижение: $name';
  }

  @override
  String navToastStyle(String name) {
    return 'Новое в коллекции: $name';
  }

  @override
  String navToastHints(int count) {
    return 'Подсказки: +$count';
  }

  @override
  String get tournamentTitle => 'Турнир недели';

  @override
  String get tournamentAbout =>
      'Пять партий против «Мастера». Выиграйте три и получите награду в коллекцию: за первый турнир доску «Янтарь», за следующий салют победы. Когда всё это уже открыто, наградой будут пять подсказок.';

  @override
  String tournamentDaysLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count дня',
      many: '$count дней',
      few: '$count дня',
      one: '$count день',
    );
    return 'До конца недели: $_temp0';
  }

  @override
  String get tournamentClaim => 'Забрать приз';

  @override
  String get tournamentWon => 'Турнир выигран. Новый — с понедельника.';

  @override
  String get tournamentLost =>
      'В этот раз не вышло. Новый турнир — с понедельника.';

  @override
  String get tournamentContinue => 'Продолжить партию';

  @override
  String tournamentGameOf(int n, int total) {
    return 'Партия $n из $total';
  }

  @override
  String get tournamentNote =>
      'Турнир не мешает обычной игре: незаконченная обычная партия дождётся вас в меню.';

  @override
  String get statsTitle => 'Статистика';

  @override
  String get statsRating => 'Рейтинг';

  @override
  String get statsGames => 'Партий';

  @override
  String get statsWinRate => 'Побед';

  @override
  String get statsStreak => 'Серия';

  @override
  String get statsBestStreak => 'Лучшая серия';

  @override
  String get statsHints => 'Подсказок';

  @override
  String get statsByLevel => 'По уровням';

  @override
  String get statsWins => 'побед';

  @override
  String get statsLosses => 'пораж.';

  @override
  String get statsMars => 'матов';

  @override
  String get statsPoints => 'очки';

  @override
  String get statsDraws => 'ничьи';

  @override
  String statsAchievements(int earned, int total) {
    return 'Достижения · $earned из $total';
  }

  @override
  String get statsSecret => 'Секретное достижение';

  @override
  String get statsSecretHint => 'Откроется само';

  @override
  String get settingsTitle => 'Настройки';

  @override
  String get settingsGroupGame => 'Партия';

  @override
  String get settingsGroupLook => 'Звук и вид';

  @override
  String get settingsGroupAbout => 'О приложении';

  @override
  String get settingsAnimationSpeed => 'Темп анимаций';

  @override
  String get settingsAutoConfirm => 'Передавать ход сразу';

  @override
  String get settingsAutoConfirmHint =>
      'Без кнопки «Готово». Переиграть ход будет нельзя.';

  @override
  String get settingsShowLastMove => 'Подсвечивать последний ход';

  @override
  String get settingsPipCountHint => 'Сколько осталось пройти каждому';

  @override
  String get settingsHeadDoublesHint => '6-6, 4-4 и 3-3 на самом первом броске';

  @override
  String get settingsHeadDoubles33 => 'Включая 3-3';

  @override
  String get settingsHeadDoubles33Hint =>
      'По некоторым правилам исключение только для 6-6 и 4-4';

  @override
  String get settingsBlockRule => 'Запрет забора';

  @override
  String get settingsBlockEachStep => 'Запрет забора на каждом шаге';

  @override
  String get settingsBlockEachStepHint =>
      'Запрещённый блок нельзя строить даже на промежуточном шаге хода';

  @override
  String get settingsLastRoll => 'Право последнего броска';

  @override
  String get settingsLastRollHint => 'По правилам Федерации. Возможна ничья';

  @override
  String get settingsRulesLink => 'Правила игры';

  @override
  String get settingsRulesNextGame =>
      'Изменения правил действуют со следующей партии.';

  @override
  String get settingsLanguage => 'Язык';

  @override
  String get settingsLanguageSystem => 'Как в системе';

  @override
  String get settingsSound => 'Звуки';

  @override
  String get settingsHaptics => 'Вибрация';

  @override
  String get settingsReduceMotion => 'Уменьшить движение';

  @override
  String get settingsReduceMotionHint => 'Короче анимации, без дуг и частиц';

  @override
  String get settingsLargeUi => 'Крупный интерфейс';

  @override
  String get settingsLargeUiHint => 'Кнопки и текст крупнее';

  @override
  String get settingsAnalytics => 'Анонимная статистика';

  @override
  String get settingsAnalyticsHint =>
      'Помогает понять, что улучшить. Без имени и переписки.';

  @override
  String settingsRateApp(String store) {
    return 'Оценить в $store';
  }

  @override
  String get settingsPrivacyPolicy => 'Политика конфиденциальности';

  @override
  String get settingsWriteUs => 'Написать разработчику';

  @override
  String get settingsEmailCopied => 'Адрес скопирован';

  @override
  String get settingsLicenses => 'Лицензии';

  @override
  String get settingsVersion => 'Версия';

  @override
  String get settingsNoMoney => 'Игра без денег: ставок и денежных призов нет.';

  @override
  String get settingsSecretOn => 'Готово';

  @override
  String get settingsSecretOff => 'Отменено';

  @override
  String get rulesTitle => 'Правила';

  @override
  String get rulesTabRules => 'Правила';

  @override
  String get rulesTabGlossary => 'Словарь';

  @override
  String get rulesSearch => 'Найти термин';

  @override
  String get rulesNothingFound => 'Ничего не нашлось';

  @override
  String get rulesScopeLong => 'длинные';

  @override
  String get rulesScopeShort => 'короткие';

  @override
  String get settingsNotifications => 'Напоминания';

  @override
  String get settingsNotificationsHint =>
      'Награда дня, турнир недели и незаконченная партия. Не чаще раза в день.';

  @override
  String get settingsNotificationsDenied =>
      'Уведомления запрещены в настройках системы';

  @override
  String get notifChannelName => 'Напоминания';

  @override
  String get notifChannelDescription =>
      'Награда дня, турнир недели и незаконченные партии';

  @override
  String get remindDailyTitle => 'Награда дня ждёт';

  @override
  String remindDailyBody(int day) {
    return 'Сегодня $day-й день серии. Загляните, чтобы неделя не началась заново.';
  }

  @override
  String get remindTournamentTitle => 'Турнир недели заканчивается';

  @override
  String remindTournamentBody(int wins, int games) {
    String _temp0 = intl.Intl.pluralLogic(
      wins,
      locale: localeName,
      other: 'Нужно ещё $wins победы',
      many: 'Нужно ещё $wins побед',
      few: 'Нужно ещё $wins победы',
      one: 'Нужна ещё $wins победа',
    );
    return '$_temp0, партий осталось: $games. Сегодня последний день.';
  }

  @override
  String get remindUnfinishedTitle => 'Партия ждёт';

  @override
  String get remindUnfinishedBody => 'Вы остановились на середине. Доиграем?';

  @override
  String get remindComebackTitle => 'Фигуры заскучали';

  @override
  String get remindComebackBody =>
      'Сыграйте партию — «Мастер» давно не проигрывал.';

  @override
  String get gameNoticeCheck => 'Шах!';

  @override
  String get gameNoticeOpponentCheck => 'Шах сопернику';

  @override
  String get gameNoticeMustAnswerCheck =>
      'Король под шахом — сначала защитите его';

  @override
  String get gamePickPiece => 'Выберите фигуру';

  @override
  String get gamePickSquare => 'Куда пойти?';

  @override
  String get gameMoves => 'Ходы партии';

  @override
  String get gameNoMovesYet => 'Ходов пока нет';

  @override
  String get gamePromoteTitle => 'Пешка становится…';

  @override
  String get gameWinMate => 'Мат! Победа';

  @override
  String get gameWinResign => 'Соперник сдался';

  @override
  String get gameLossMate => 'Мат. Поражение';

  @override
  String get gameDrawStalemate => 'Пат — ничья';

  @override
  String get gameDrawRepetition => 'Позиция повторилась трижды — ничья';

  @override
  String get gameDrawFifty => '50 ходов без взятий — ничья';

  @override
  String get gameDrawMaterial => 'Мата не поставить — ничья';

  @override
  String get gameVariantChess => 'Шахматы';

  @override
  String get gameYouPlayWhite => 'Вы играете белыми';

  @override
  String get gameYouPlayBlack => 'Вы играете чёрными';

  @override
  String get drawPick =>
      'Под одной карточкой белая пешка, под другой чёрная. Откройте любую.';

  @override
  String get drawWhite => 'Белая! Вы играете белыми и ходите первым.';

  @override
  String get drawBlack => 'Чёрная. Вы играете чёрными, первым ходит соперник.';

  @override
  String get drawPlay => 'Играть';

  @override
  String get drawLeft => 'Левая карточка';

  @override
  String get drawRight => 'Правая карточка';

  @override
  String get menuSideWhite => 'Белыми';

  @override
  String get menuSideRandom => 'Жребий';

  @override
  String get menuSideBlack => 'Чёрными';

  @override
  String get menuSideWhiteAbout => 'Вы ходите первыми.';

  @override
  String get menuSideRandomAbout =>
      'Перед партией — жребий: откройте карточку с пешкой.';

  @override
  String get menuSideBlackAbout => 'Компьютер ходит первым.';

  @override
  String get settingsCoordinates => 'Буквы и цифры на доске';

  @override
  String get settingsBattle => 'Анимация боя';

  @override
  String get settingsBattleHint =>
      'Армии персонажей: при взятии — схватка над доской';

  @override
  String get settingsGroupRules => 'Правила';

  @override
  String get collectionTabPacks => 'Наборы';

  @override
  String get collectionUnlockStore => 'Набор оформления';

  @override
  String collectionUnlockPack(String name) {
    return 'Входит в набор «$name»';
  }

  @override
  String get packChosen => 'Выбран';

  @override
  String get packModified => 'изменён';

  @override
  String get packApply => 'Выбрать набор';

  @override
  String get packRestore => 'Вернуть набор';

  @override
  String packWatch(int done, int need) {
    return 'Ролик $done из $need';
  }

  @override
  String get packIncludes => 'В набор входит';

  @override
  String get packSoon => 'Скоро новый набор';

  @override
  String get packOwned => 'Открыт';

  @override
  String get packTitle => 'Набор';

  @override
  String get rulesNotationTitle => 'Запись ходов';

  @override
  String get rulesNotationIntro =>
      'Так ходы записаны в списке ходов партии. Буква — фигура, потом поле, куда она пошла; номер — пара ходов белых и чёрных.';

  @override
  String get stickersNardyText =>
      'Любишь ставить мат? Попробуй Нарды — там тоже всё решает расчёт, а кубики добавляют азарта.';

  @override
  String get stickersNardyOpen => 'Нарды в RuStore';

  @override
  String get packFree => 'Бесплатно';

  @override
  String get packFreeOpen => 'Открыть бесплатно';

  @override
  String get packOpen => 'Открыть';

  @override
  String get settingsDragAssist => 'Фигура в руке';

  @override
  String get settingsDragAssistHint =>
      'Как видно клетку под пальцем при перетаскивании';

  @override
  String get settingsDragLoupe => 'Лупа';

  @override
  String get settingsDragLift => 'Над пальцем';

  @override
  String get settingsDragOff => 'Обычно';

  @override
  String get stickersShumokOpenAppStore => 'Шумок в App Store';

  @override
  String gameUndoCount(int count) {
    return 'Отменить · $count';
  }

  @override
  String get gameUndoOutTitle => 'Бесплатные отмены закончились';

  @override
  String get gameUndoOutText =>
      'Посмотреть короткий ролик, чтобы взять ход назад?';

  @override
  String get settingsSourceCode => 'Исходный код';

  @override
  String get settingsSourceCodeHint =>
      'GNU GPL v3 · github.com/nightdevcraft/chess';

  @override
  String get stickersNardyOpenAppStore => 'Нарды в App Store';

  @override
  String get settingsDemoKeys => 'Демо-ключи';

  @override
  String get settingsGroupOurApps => 'Наши приложения';

  @override
  String get ourAppsShumok => 'Шумок';

  @override
  String get ourAppsShumokAbout => 'Дождь, море и белый шум для сна';

  @override
  String get ourAppsNardy => 'Нарды';

  @override
  String get ourAppsNardyAbout => 'Длинные и короткие, с компьютером и вдвоём';

  @override
  String get ourAppsOpen => 'Открыть';

  @override
  String get updateAvailable => 'Доступна новая версия';

  @override
  String updateAvailableVersion(String version) {
    return 'Доступна версия $version';
  }

  @override
  String get updateRequired => 'Эта версия устарела, обновите приложение';

  @override
  String get updateAction => 'Обновить';

  @override
  String get updateDismiss => 'Скрыть';
}
