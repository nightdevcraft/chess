// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Chess';

  @override
  String get collectionTitle => 'Collection';

  @override
  String get collectionTabBoards => 'Boards';

  @override
  String get collectionTabPieces => 'Pieces';

  @override
  String get collectionTabTrails => 'Trails';

  @override
  String get collectionTabWin => 'Victory';

  @override
  String collectionOwned(int owned, int total) {
    return '$owned of $total unlocked';
  }

  @override
  String get collectionSelected => 'Selected';

  @override
  String get collectionUnlocked => 'Unlocked';

  @override
  String get collectionWatch => 'Watch video';

  @override
  String get adLoading => 'Loading…';

  @override
  String get collectionAdFailed => 'The video didn\'t load. Try again later.';

  @override
  String get collectionFree => 'Unlocked from the start';

  @override
  String collectionUnlockWins(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Win $count games',
      one: 'Win 1 game',
    );
    return '$_temp0';
  }

  @override
  String collectionUnlockStreak(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Win $count games in a row',
      one: 'Win 1 game in a row',
    );
    return '$_temp0';
  }

  @override
  String get collectionUnlockBeatMaster => 'Beat the Master';

  @override
  String get collectionUnlockDaily => 'Day 7 daily reward';

  @override
  String get collectionUnlockTournament => 'Win a weekly tournament';

  @override
  String collectionUnlockTournaments(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Win $count weekly tournaments',
      one: 'Win 1 weekly tournament',
    );
    return '$_temp0';
  }

  @override
  String collectionUnlockPuzzles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Solve $count puzzles',
      one: 'Solve 1 puzzle',
    );
    return '$_temp0';
  }

  @override
  String get collectionUnlockTutorial => 'Finish the tutorial';

  @override
  String collectionUnlockGames(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Play $count games',
      one: 'Play 1 game',
    );
    return '$_temp0';
  }

  @override
  String collectionUnlockMars(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Win $count games by checkmate',
      one: 'Win 1 game by checkmate',
    );
    return '$_temp0';
  }

  @override
  String collectionUnlockRating(int count) {
    return 'Reach a $count rating';
  }

  @override
  String collectionUnlockAchievements(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Earn $count achievements',
      one: 'Earn 1 achievement',
    );
    return '$_temp0';
  }

  @override
  String get dailyTitle => 'Daily reward';

  @override
  String dailyRare(String name) {
    return 'Day 7 — a rare reward: $name!';
  }

  @override
  String dailyHints(int day, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+$count hints',
      one: '+1 hint',
    );
    return 'Day $day: $_temp0';
  }

  @override
  String get dailyNote =>
      'Come back every day. Miss a day and the week starts over.';

  @override
  String get dailyClaim => 'Claim';

  @override
  String get boardOffHere => 'Bear off here';

  @override
  String get boardOff => 'Bear off';

  @override
  String get collectionTabStickers => 'Stickers';

  @override
  String collectionUnlockAchievement(String name) {
    return 'Achievement: $name';
  }

  @override
  String get collectionUnlockSecret => 'Secret condition';

  @override
  String get collectionEventHint => 'Take a hint';

  @override
  String get collectionEventDuo => 'Play a two-player game';

  @override
  String get collectionEventHistory => 'Open the move list of a game';

  @override
  String get collectionEventBearOff => 'Promote a pawn';

  @override
  String get collectionEventLoss => 'Lose your first game';

  @override
  String get collectionEventRematch => 'Win right after a loss';

  @override
  String get stickersAbout =>
      'Send unlocked stickers to your friends. Collect them all to unlock the whole pack for Telegram.';

  @override
  String get stickersShare => 'Share';

  @override
  String get stickersWholePack => 'Whole pack in Telegram';

  @override
  String get stickersShumokText =>
      'Can\'t sleep? Shumok has rain, sea and white noise to help you drift off.';

  @override
  String get stickersShumokOpen => 'Shumok on RuStore';

  @override
  String gameNewSticker(String name) {
    return 'New sticker: $name';
  }

  @override
  String get stickersCardFooter => 'Chess · NightDevCraft';

  @override
  String stickersShareText(String name, String link) {
    return 'New sticker in my collection: $name. Fancy a game of chess? $link';
  }

  @override
  String get stickersShareFailed => 'Couldn\'t share. Please try again.';

  @override
  String get tutorialTitle => 'Tutorial';

  @override
  String get tutorialPractice => 'Practice vs Novice';

  @override
  String get tutorialPracticeNote =>
      'In practice games, a hint shows the best move. Finish all the lessons to get three free hints.';

  @override
  String tutorialHintLine(String hint) {
    return 'Hint: $hint';
  }

  @override
  String get tutorialNextLesson => 'Next lesson';

  @override
  String get tutorialDone => 'Done';

  @override
  String get tutorialHint => 'Hint';

  @override
  String get tutorialNext => 'Next';

  @override
  String get tutorialRetry => 'Try again';

  @override
  String get puzzlesTitle => 'Puzzles';

  @override
  String get puzzlesWhiteToMove => 'White to move. Find the best move.';

  @override
  String get puzzlesBlackToMove => 'Black to move. Find the best move.';

  @override
  String get puzzlesGood => 'Correct! Your opponent replies — keep going.';

  @override
  String get puzzlesShow => 'Show answer';

  @override
  String get puzzlesThemeMate1 => 'Mate in 1';

  @override
  String get puzzlesThemeMate2 => 'Mate in 2';

  @override
  String get puzzlesThemeMate3 => 'Mate in 3';

  @override
  String get puzzlesThemeMaterial => 'Win material';

  @override
  String get puzzlesEmpty => 'Puzzles failed to load. Try restarting the app.';

  @override
  String get puzzlesSolved => 'Correct! Puzzle solved.';

  @override
  String get puzzlesWrong => 'There is a stronger move — the arrow shows it.';

  @override
  String puzzlesPuzzleN(int number) {
    return 'Puzzle $number';
  }

  @override
  String puzzlesCounter(int index, int total) {
    return '$index of $total';
  }

  @override
  String get puzzlesNext => 'Next puzzle';

  @override
  String get puzzlesRetry => 'Try again';

  @override
  String get puzzlesSkip => 'Next';

  @override
  String get gameLevelNovice => 'Novice';

  @override
  String get gameLevelAmateur => 'Amateur';

  @override
  String get gameLevelMaster => 'Master';

  @override
  String get gameSideWhite => 'White';

  @override
  String get gameSideBlack => 'Black';

  @override
  String get gameTurnWhite => 'White\'s turn';

  @override
  String get gameTurnBlack => 'Black\'s turn';

  @override
  String get gameNoticeLastRoll => 'Last roll';

  @override
  String get gameNoticeNoMovesPass => 'No moves, turn skipped';

  @override
  String get gameNoticeCannotMove => 'This piece can\'t move now';

  @override
  String get gameNoticeOpponentNoMoves => 'Opponent has no moves';

  @override
  String get gameNoticeOpponentLastRoll => 'Opponent takes the last roll';

  @override
  String get gameHintsOutTitle => 'Out of hints';

  @override
  String get gameHintsOutText => 'Watch a video to get a hint?';

  @override
  String get gameVideoFailed => 'The video didn\'t load. Try again later.';

  @override
  String get gameNo => 'No';

  @override
  String get gameWatch => 'Watch';

  @override
  String get gameRollHistory => 'Roll history';

  @override
  String gameTempo(String speed) {
    return 'Speed: $speed';
  }

  @override
  String get gameResign => 'Resign';

  @override
  String get gameResignTitle => 'Resign?';

  @override
  String gameResignDuo(String side) {
    return '$side resigns. The opponent wins.';
  }

  @override
  String get gameResignText => 'The game will count as a loss.';

  @override
  String get gameKeepPlaying => 'Keep playing';

  @override
  String get gameAbandonTitle => 'Start a new game?';

  @override
  String get gameAbandonText => 'The unfinished game will count as a loss.';

  @override
  String get gameAbandonDuoText =>
      'The unfinished two-player game will be deleted.';

  @override
  String get gameAbandonConfirm => 'Start new';

  @override
  String get gameAbandonCancel => 'Cancel';

  @override
  String get gameToMenu => 'Menu';

  @override
  String get gameClassicPieces => 'Classic pieces';

  @override
  String get gameMatchMenu => 'Game menu';

  @override
  String gameNameShort(String name) {
    return '$name · short';
  }

  @override
  String get gameYou => 'You';

  @override
  String get gameMovePlayed => 'Move played. Tap Done or undo';

  @override
  String get gamePickPoint => 'Pick a point';

  @override
  String get gameOpponentMoving => 'Opponent is moving…';

  @override
  String get gameRoll => 'Roll';

  @override
  String get gameUndo => 'Undo';

  @override
  String get gameHint => 'Hint';

  @override
  String gameHintDotCount(int count) {
    return 'Hint · $count';
  }

  @override
  String gameHintCount(int count) {
    return 'Hint $count';
  }

  @override
  String get gameDone => 'Done';

  @override
  String get gameOpeningTitle => 'Rolling for the first move';

  @override
  String get gameYouFirst => 'You play white and move first';

  @override
  String get gameOpponentFirst => 'Opponent plays white and moves first';

  @override
  String get gameDraw => 'Draw';

  @override
  String gameSideWon(String side) {
    return '$side wins!';
  }

  @override
  String get gameWin => 'Victory!';

  @override
  String get gameLoss => 'Defeat';

  @override
  String get gameDrawNote => 'Points split';

  @override
  String gamePoints(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count points',
      one: '$count point',
    );
    return '$_temp0';
  }

  @override
  String gameWinStreak(int count) {
    return 'Win streak: $count';
  }

  @override
  String gameTournamentProgress(int wins, int played, int need) {
    return 'Weekly tournament: $wins of $played ($need needed)';
  }

  @override
  String get gameNextGame => 'Next game';

  @override
  String get gameAnotherGame => 'Play again';

  @override
  String gameVariantMove(String variant, int number) {
    return '$variant · move $number';
  }

  @override
  String get gameStatusMoving => 'moving…';

  @override
  String get gameStatusYourTurn => 'your turn';

  @override
  String get gameRecentRolls => 'RECENT ROLLS';

  @override
  String gameBorneOff(int count) {
    return '$count of 15 borne off';
  }

  @override
  String get gameLeftToPlay => 'Left to play';

  @override
  String get gameWaiting => 'waiting';

  @override
  String get gameOpeningReroll => 'Rolling again…';

  @override
  String get gameOpeningTie => 'A tie — rolling again';

  @override
  String get gameOpeningStart => 'Start the game';

  @override
  String get menuTitle => 'Chess';

  @override
  String get menuSubtitle => 'vs computer or two players · offline';

  @override
  String get menuSettings => 'Settings';

  @override
  String get menuFirstTimeTitle => 'New to chess?';

  @override
  String get menuFirstTimeBody => 'A 5-minute tutorial with tasks on the board';

  @override
  String get menuContinueGame => 'Continue game';

  @override
  String get menuNewGame => 'New game';

  @override
  String get menuPlay => 'Play';

  @override
  String get menuContinueDuo => 'Continue two-player game';

  @override
  String get menuTutorial => 'Tutorial';

  @override
  String get menuTutorialDone => 'Completed';

  @override
  String menuTutorialLessons(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lessons',
      one: '$count lesson',
    );
    return '$_temp0';
  }

  @override
  String get menuPuzzles => 'Puzzles';

  @override
  String menuPuzzlesSolved(int count) {
    return 'Solved: $count';
  }

  @override
  String get menuTournament => 'Tournament';

  @override
  String get menuStyles => 'Collection';

  @override
  String menuStylesCount(int owned, int total) {
    return '$owned of $total';
  }

  @override
  String get menuStats => 'Stats';

  @override
  String menuRating(int rating) {
    return 'Rating $rating';
  }

  @override
  String get menuRules => 'Rules';

  @override
  String get menuRulesSubtitle => 'And a glossary';

  @override
  String menuDailyWaiting(int day) {
    return 'Daily reward $day of 7 is waiting';
  }

  @override
  String get menuTipOfDay => 'Tip of the day';

  @override
  String get menuTournamentNewWeek => 'New week';

  @override
  String get menuTournamentWon => 'Won';

  @override
  String get menuTournamentClaim => 'Claim your prize';

  @override
  String get menuTournamentFailed => 'Not this time';

  @override
  String menuTournamentProgress(int wins, int played) {
    return '$wins of $played won';
  }

  @override
  String get menuLevelNovice => 'Novice';

  @override
  String get menuLevelAmateur => 'Amateur';

  @override
  String get menuLevelMaster => 'Master';

  @override
  String get menuLevelNoviceAbout =>
      'Makes plenty of mistakes. Good for your first games.';

  @override
  String get menuLevelAmateurAbout =>
      'Spots simple threats. Plays a solid game.';

  @override
  String get menuLevelMasterAbout =>
      'Plays like a strong club player. No mercy.';

  @override
  String get menuModeLong => 'Long';

  @override
  String get menuModeShort => 'Short';

  @override
  String get menuDuo => 'Two players';

  @override
  String get menuDuoAbout => 'Take turns on one device. Unrated.';

  @override
  String get playTitle => 'Play';

  @override
  String get playSubtitle => 'Against the computer or a friend, fully offline';

  @override
  String get playRating => 'Rating';

  @override
  String get playStreak => 'Streak';

  @override
  String get playStart => 'Start game';

  @override
  String get playDuoFirstMove => 'White moves first. Decide who plays white';

  @override
  String get playFirstMove => 'White moves first';

  @override
  String get playSavedHeader => 'UNFINISHED GAME';

  @override
  String playSavedMove(int n) {
    return 'move $n';
  }

  @override
  String get playSavedLong => 'long';

  @override
  String get playSavedShort => 'short';

  @override
  String get playContinue => 'Continue';

  @override
  String playDailyTitle(int day) {
    return 'Daily reward · $day of 7';
  }

  @override
  String get playDailyClaimed => 'Daily reward claimed';

  @override
  String get playDailyClaim => 'Claim';

  @override
  String get navPlay => 'Play';

  @override
  String get navTutorial => 'Tutorial';

  @override
  String get navPuzzles => 'Puzzles';

  @override
  String get navTournament => 'Tournament';

  @override
  String get navStyles => 'Collection';

  @override
  String get navStats => 'Stats';

  @override
  String get navRules => 'Rules';

  @override
  String get navSettings => 'Settings';

  @override
  String get navBackToMenu => 'Menu';

  @override
  String navToastAchievement(String name) {
    return 'Achievement: $name';
  }

  @override
  String navToastStyle(String name) {
    return 'New in your collection: $name';
  }

  @override
  String navToastHints(int count) {
    return 'Hints: +$count';
  }

  @override
  String get tournamentTitle => 'Weekly tournament';

  @override
  String get tournamentAbout =>
      'Five games against the Master. Win three to earn a collection reward: the Amber board for your first tournament, then the Fireworks win effect. Once you have both, the prize is five hints.';

  @override
  String tournamentDaysLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days left this week',
      one: '$count day left this week',
    );
    return '$_temp0';
  }

  @override
  String get tournamentClaim => 'Claim prize';

  @override
  String get tournamentWon => 'Tournament won. The next one starts on Monday.';

  @override
  String get tournamentLost =>
      'Not this time. A new tournament starts on Monday.';

  @override
  String get tournamentContinue => 'Continue game';

  @override
  String tournamentGameOf(int n, int total) {
    return 'Game $n of $total';
  }

  @override
  String get tournamentNote =>
      'The tournament doesn\'t get in the way of regular play: your unfinished regular game will be waiting in the menu.';

  @override
  String get statsTitle => 'Stats';

  @override
  String get statsRating => 'Rating';

  @override
  String get statsGames => 'Games';

  @override
  String get statsWinRate => 'Win rate';

  @override
  String get statsStreak => 'Streak';

  @override
  String get statsBestStreak => 'Best streak';

  @override
  String get statsHints => 'Hints';

  @override
  String get statsByLevel => 'By level';

  @override
  String get statsWins => 'wins';

  @override
  String get statsLosses => 'losses';

  @override
  String get statsMars => 'mates';

  @override
  String get statsPoints => 'points';

  @override
  String get statsDraws => 'draws';

  @override
  String statsAchievements(int earned, int total) {
    return 'Achievements · $earned of $total';
  }

  @override
  String get statsSecret => 'Secret achievement';

  @override
  String get statsSecretHint => 'Unlocks on its own';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsGroupGame => 'Game';

  @override
  String get settingsGroupLook => 'Sound and display';

  @override
  String get settingsGroupAbout => 'About';

  @override
  String get settingsAnimationSpeed => 'Animation speed';

  @override
  String get settingsAutoConfirm => 'End turn automatically';

  @override
  String get settingsAutoConfirmHint =>
      'No Done button. You won\'t be able to undo moves.';

  @override
  String get settingsShowLastMove => 'Highlight the last move';

  @override
  String get settingsPipCountHint => 'How far each player still has to go';

  @override
  String get settingsHeadDoublesHint =>
      '6-6, 4-4 and 3-3 on the very first roll';

  @override
  String get settingsHeadDoubles33 => 'Including 3-3';

  @override
  String get settingsHeadDoubles33Hint =>
      'Some rule sets allow this only for 6-6 and 4-4';

  @override
  String get settingsBlockRule => 'No full block';

  @override
  String get settingsBlockEachStep => 'Block check on every step';

  @override
  String get settingsBlockEachStepHint =>
      'The forbidden block can\'t be formed even on an in-between step of a move';

  @override
  String get settingsLastRoll => 'Last roll';

  @override
  String get settingsLastRollHint => 'Federation rules. A draw is possible';

  @override
  String get settingsRulesLink => 'Game rules';

  @override
  String get settingsRulesNextGame =>
      'Rule changes take effect from the next game.';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get settingsLanguageSystem => 'System';

  @override
  String get settingsSound => 'Sounds';

  @override
  String get settingsHaptics => 'Vibration';

  @override
  String get settingsReduceMotion => 'Reduce motion';

  @override
  String get settingsReduceMotionHint =>
      'Shorter animations, no arcs or particles';

  @override
  String get settingsLargeUi => 'Large interface';

  @override
  String get settingsLargeUiHint => 'Bigger buttons and text';

  @override
  String get settingsAnalytics => 'Anonymous usage data';

  @override
  String get settingsAnalyticsHint =>
      'Helps us see what to improve. No names or messages.';

  @override
  String settingsRateApp(String store) {
    return 'Rate on $store';
  }

  @override
  String get settingsPrivacyPolicy => 'Privacy policy';

  @override
  String get settingsWriteUs => 'Contact the developer';

  @override
  String get settingsEmailCopied => 'Address copied';

  @override
  String get settingsLicenses => 'Licenses';

  @override
  String get settingsVersion => 'Version';

  @override
  String get settingsNoMoney => 'No real money: no bets and no cash prizes.';

  @override
  String get settingsSecretOn => 'Done';

  @override
  String get settingsSecretOff => 'Undone';

  @override
  String get rulesTitle => 'Rules';

  @override
  String get rulesTabRules => 'Rules';

  @override
  String get rulesTabGlossary => 'Glossary';

  @override
  String get rulesSearch => 'Search terms';

  @override
  String get rulesNothingFound => 'Nothing found';

  @override
  String get rulesScopeLong => 'long';

  @override
  String get rulesScopeShort => 'short';

  @override
  String get settingsNotifications => 'Reminders';

  @override
  String get settingsNotificationsHint =>
      'Daily reward, weekly tournament and unfinished games. At most once a day.';

  @override
  String get settingsNotificationsDenied =>
      'Notifications are turned off in system settings';

  @override
  String get notifChannelName => 'Reminders';

  @override
  String get notifChannelDescription =>
      'Daily reward, weekly tournament and unfinished games';

  @override
  String get remindDailyTitle => 'Your daily reward is waiting';

  @override
  String remindDailyBody(int day) {
    return 'Today is day $day of your streak. Drop by so the week doesn\'t start over.';
  }

  @override
  String get remindTournamentTitle => 'The weekly tournament ends today';

  @override
  String remindTournamentBody(int wins, int games) {
    String _temp0 = intl.Intl.pluralLogic(
      wins,
      locale: localeName,
      other: 'You need $wins more wins',
      one: 'You need 1 more win',
    );
    return '$_temp0 with $games games left. Today is the last day.';
  }

  @override
  String get remindUnfinishedTitle => 'Your game is waiting';

  @override
  String get remindUnfinishedBody =>
      'You stopped halfway through. Shall we finish it?';

  @override
  String get remindComebackTitle => 'The pieces are getting bored';

  @override
  String get remindComebackBody =>
      'Play a game — the Master hasn\'t lost in a while.';

  @override
  String get gameNoticeCheck => 'Check!';

  @override
  String get gameNoticeOpponentCheck => 'Check!';

  @override
  String get gameNoticeMustAnswerCheck =>
      'Your king is in check — deal with that first';

  @override
  String get gamePickPiece => 'Pick a piece';

  @override
  String get gamePickSquare => 'Where to?';

  @override
  String get gameMoves => 'Moves';

  @override
  String get gameNoMovesYet => 'No moves yet';

  @override
  String get gamePromoteTitle => 'Promote to…';

  @override
  String get gameWinMate => 'Checkmate! You win';

  @override
  String get gameWinResign => 'Opponent resigned';

  @override
  String get gameLossMate => 'Checkmated';

  @override
  String get gameDrawStalemate => 'Stalemate — draw';

  @override
  String get gameDrawRepetition => 'Threefold repetition — draw';

  @override
  String get gameDrawFifty => '50 moves without a capture — draw';

  @override
  String get gameDrawMaterial => 'Not enough material — draw';

  @override
  String get gameVariantChess => 'Chess';

  @override
  String get gameYouPlayWhite => 'You play white';

  @override
  String get gameYouPlayBlack => 'You play black';

  @override
  String get drawPick =>
      'One card hides a white pawn, the other a black one. Turn one over.';

  @override
  String get drawWhite => 'White! You play White and move first.';

  @override
  String get drawBlack => 'Black. You play Black, your opponent moves first.';

  @override
  String get drawPlay => 'Play';

  @override
  String get drawLeft => 'Left card';

  @override
  String get drawRight => 'Right card';

  @override
  String get menuSideWhite => 'White';

  @override
  String get menuSideRandom => 'Draw lots';

  @override
  String get menuSideBlack => 'Black';

  @override
  String get menuSideWhiteAbout => 'You move first.';

  @override
  String get menuSideRandomAbout =>
      'Before the game, turn over a card to find your pawn.';

  @override
  String get menuSideBlackAbout => 'The computer moves first.';

  @override
  String get settingsCoordinates => 'Board coordinates';

  @override
  String get settingsBattle => 'Battle animation';

  @override
  String get settingsBattleHint =>
      'Character armies: a duel above the board on every capture';

  @override
  String get settingsGroupRules => 'Rules';

  @override
  String get collectionTabPacks => 'Packs';

  @override
  String get collectionUnlockStore => 'Style pack';

  @override
  String collectionUnlockPack(String name) {
    return 'Part of the $name pack';
  }

  @override
  String get packChosen => 'Selected';

  @override
  String get packModified => 'modified';

  @override
  String get packApply => 'Use pack';

  @override
  String get packRestore => 'Restore pack';

  @override
  String packWatch(int done, int need) {
    return 'Video $done of $need';
  }

  @override
  String get packIncludes => 'Included';

  @override
  String get packSoon => 'New pack coming soon';

  @override
  String get packOwned => 'Unlocked';

  @override
  String get packTitle => 'Pack';

  @override
  String get rulesNotationTitle => 'Move notation';

  @override
  String get rulesNotationIntro =>
      'This is how moves appear in the game\'s move list. A letter for the piece, then the square it moved to; each number is a pair of White\'s and Black\'s moves.';

  @override
  String get stickersNardyText =>
      'Love delivering mate? Try Backgammon: calculation wins there too, and the dice add excitement.';

  @override
  String get stickersNardyOpen => 'Backgammon on RuStore';

  @override
  String get packFree => 'Free';

  @override
  String get packFreeOpen => 'Unlock for free';

  @override
  String get packOpen => 'Unlock';

  @override
  String get settingsDragAssist => 'Dragging a piece';

  @override
  String get settingsDragAssistHint =>
      'How to show the square under your finger';

  @override
  String get settingsDragLoupe => 'Magnifier';

  @override
  String get settingsDragLift => 'Above finger';

  @override
  String get settingsDragOff => 'Plain';

  @override
  String get stickersShumokOpenAppStore => 'Shumok on the App Store';

  @override
  String gameUndoCount(int count) {
    return 'Undo · $count';
  }

  @override
  String get gameUndoOutTitle => 'No free undos left';

  @override
  String get gameUndoOutText => 'Watch a short video to take the move back?';

  @override
  String get settingsSourceCode => 'Source code';

  @override
  String get settingsSourceCodeHint =>
      'GNU GPL v3 · github.com/nightdevcraft/chess';

  @override
  String get stickersNardyOpenAppStore => 'Backgammon on the App Store';

  @override
  String get settingsDemoKeys => 'Demo keys';

  @override
  String get settingsGroupOurApps => 'Our apps';

  @override
  String get ourAppsShumok => 'Shumok';

  @override
  String get ourAppsShumokAbout => 'Rain, sea and white noise for sleep';

  @override
  String get ourAppsNardy => 'Backgammon';

  @override
  String get ourAppsNardyAbout => 'Long & short, vs computer or a friend';

  @override
  String get ourAppsOpen => 'Open';

  @override
  String get updateAvailable => 'A new version is available';

  @override
  String updateAvailableVersion(String version) {
    return 'Version $version is available';
  }

  @override
  String get updateRequired =>
      'This version is out of date, please update the app';

  @override
  String get updateAction => 'Update';

  @override
  String get updateDismiss => 'Dismiss';
}
