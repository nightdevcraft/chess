import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ru.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ru'),
  ];

  /// No description provided for @appName.
  ///
  /// In ru, this message translates to:
  /// **'Шахматы'**
  String get appName;

  /// No description provided for @collectionTitle.
  ///
  /// In ru, this message translates to:
  /// **'Коллекция'**
  String get collectionTitle;

  /// No description provided for @collectionTabBoards.
  ///
  /// In ru, this message translates to:
  /// **'Доски'**
  String get collectionTabBoards;

  /// No description provided for @collectionTabPieces.
  ///
  /// In ru, this message translates to:
  /// **'Фигуры'**
  String get collectionTabPieces;

  /// No description provided for @collectionTabTrails.
  ///
  /// In ru, this message translates to:
  /// **'След хода'**
  String get collectionTabTrails;

  /// No description provided for @collectionTabWin.
  ///
  /// In ru, this message translates to:
  /// **'Победа'**
  String get collectionTabWin;

  /// No description provided for @collectionOwned.
  ///
  /// In ru, this message translates to:
  /// **'Открыто {owned} из {total}'**
  String collectionOwned(int owned, int total);

  /// No description provided for @collectionSelected.
  ///
  /// In ru, this message translates to:
  /// **'Выбрано'**
  String get collectionSelected;

  /// No description provided for @collectionUnlocked.
  ///
  /// In ru, this message translates to:
  /// **'Открыто'**
  String get collectionUnlocked;

  /// No description provided for @collectionWatch.
  ///
  /// In ru, this message translates to:
  /// **'За ролик'**
  String get collectionWatch;

  /// No description provided for @adLoading.
  ///
  /// In ru, this message translates to:
  /// **'Загружаем…'**
  String get adLoading;

  /// No description provided for @collectionAdFailed.
  ///
  /// In ru, this message translates to:
  /// **'Ролик не загрузился. Попробуйте позже.'**
  String get collectionAdFailed;

  /// No description provided for @collectionFree.
  ///
  /// In ru, this message translates to:
  /// **'Открыто сразу'**
  String get collectionFree;

  /// No description provided for @collectionUnlockWins.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} победа} few{{count} победы} many{{count} побед} other{{count} победы}}'**
  String collectionUnlockWins(int count);

  /// No description provided for @collectionUnlockStreak.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{Серия из {count} победы} other{Серия из {count} побед}}'**
  String collectionUnlockStreak(int count);

  /// No description provided for @collectionUnlockBeatMaster.
  ///
  /// In ru, this message translates to:
  /// **'Победа над «Мастером»'**
  String get collectionUnlockBeatMaster;

  /// No description provided for @collectionUnlockDaily.
  ///
  /// In ru, this message translates to:
  /// **'Награда 7-го дня'**
  String get collectionUnlockDaily;

  /// No description provided for @collectionUnlockTournament.
  ///
  /// In ru, this message translates to:
  /// **'Победа в турнире недели'**
  String get collectionUnlockTournament;

  /// No description provided for @collectionUnlockTournaments.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} победа в турнире недели} few{{count} победы в турнирах недели} many{{count} побед в турнирах недели} other{{count} победы в турнирах недели}}'**
  String collectionUnlockTournaments(int count);

  /// No description provided for @collectionUnlockPuzzles.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} решённая задача} few{{count} решённые задачи} many{{count} решённых задач} other{{count} решённой задачи}}'**
  String collectionUnlockPuzzles(int count);

  /// No description provided for @collectionUnlockTutorial.
  ///
  /// In ru, this message translates to:
  /// **'Пройти обучение'**
  String get collectionUnlockTutorial;

  /// No description provided for @collectionUnlockGames.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} сыгранная партия} few{{count} сыгранные партии} many{{count} сыгранных партий} other{{count} сыгранной партии}}'**
  String collectionUnlockGames(int count);

  /// No description provided for @collectionUnlockMars.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} победа матом} few{{count} победы матом} many{{count} побед матом} other{{count} победы матом}}'**
  String collectionUnlockMars(int count);

  /// No description provided for @collectionUnlockRating.
  ///
  /// In ru, this message translates to:
  /// **'Рейтинг {count}'**
  String collectionUnlockRating(int count);

  /// No description provided for @collectionUnlockAchievements.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} достижение} few{{count} достижения} many{{count} достижений} other{{count} достижения}}'**
  String collectionUnlockAchievements(int count);

  /// No description provided for @dailyTitle.
  ///
  /// In ru, this message translates to:
  /// **'Награда дня'**
  String get dailyTitle;

  /// No description provided for @dailyRare.
  ///
  /// In ru, this message translates to:
  /// **'Седьмой день — редкая награда: «{name}»!'**
  String dailyRare(String name);

  /// No description provided for @dailyHints.
  ///
  /// In ru, this message translates to:
  /// **'День {day}: {count, plural, one{+{count} подсказка} few{+{count} подсказки} many{+{count} подсказок} other{+{count} подсказки}}'**
  String dailyHints(int day, int count);

  /// No description provided for @dailyNote.
  ///
  /// In ru, this message translates to:
  /// **'Заходите каждый день. Если пропустить день, неделя начнётся заново.'**
  String get dailyNote;

  /// No description provided for @dailyClaim.
  ///
  /// In ru, this message translates to:
  /// **'Забрать'**
  String get dailyClaim;

  /// No description provided for @boardOffHere.
  ///
  /// In ru, this message translates to:
  /// **'Вывести сюда'**
  String get boardOffHere;

  /// No description provided for @boardOff.
  ///
  /// In ru, this message translates to:
  /// **'Вывести'**
  String get boardOff;

  /// No description provided for @collectionTabStickers.
  ///
  /// In ru, this message translates to:
  /// **'Стикеры'**
  String get collectionTabStickers;

  /// No description provided for @collectionUnlockAchievement.
  ///
  /// In ru, this message translates to:
  /// **'Достижение «{name}»'**
  String collectionUnlockAchievement(String name);

  /// No description provided for @collectionUnlockSecret.
  ///
  /// In ru, this message translates to:
  /// **'Секретное условие'**
  String get collectionUnlockSecret;

  /// No description provided for @collectionEventHint.
  ///
  /// In ru, this message translates to:
  /// **'Возьмите подсказку'**
  String get collectionEventHint;

  /// No description provided for @collectionEventDuo.
  ///
  /// In ru, this message translates to:
  /// **'Сыграйте партию вдвоём'**
  String get collectionEventDuo;

  /// No description provided for @collectionEventHistory.
  ///
  /// In ru, this message translates to:
  /// **'Откройте список ходов партии'**
  String get collectionEventHistory;

  /// No description provided for @collectionEventBearOff.
  ///
  /// In ru, this message translates to:
  /// **'Проведите пешку в ферзи'**
  String get collectionEventBearOff;

  /// No description provided for @collectionEventLoss.
  ///
  /// In ru, this message translates to:
  /// **'Первое поражение'**
  String get collectionEventLoss;

  /// No description provided for @collectionEventRematch.
  ///
  /// In ru, this message translates to:
  /// **'Отыграйтесь после поражения'**
  String get collectionEventRematch;

  /// No description provided for @stickersAbout.
  ///
  /// In ru, this message translates to:
  /// **'Открытые стикеры можно отправлять друзьям. Соберите все, и откроется весь набор для Telegram.'**
  String get stickersAbout;

  /// No description provided for @stickersShare.
  ///
  /// In ru, this message translates to:
  /// **'Поделиться'**
  String get stickersShare;

  /// No description provided for @stickersWholePack.
  ///
  /// In ru, this message translates to:
  /// **'Весь набор в Telegram'**
  String get stickersWholePack;

  /// No description provided for @stickersShumokText.
  ///
  /// In ru, this message translates to:
  /// **'Не спится? В Шумке есть дождь, море и белый шум, чтобы уснуть.'**
  String get stickersShumokText;

  /// No description provided for @stickersShumokOpen.
  ///
  /// In ru, this message translates to:
  /// **'Шумок в RuStore'**
  String get stickersShumokOpen;

  /// No description provided for @gameNewSticker.
  ///
  /// In ru, this message translates to:
  /// **'Новый стикер: «{name}»'**
  String gameNewSticker(String name);

  /// No description provided for @stickersCardFooter.
  ///
  /// In ru, this message translates to:
  /// **'Шахматы · NightDevCraft'**
  String get stickersCardFooter;

  /// No description provided for @stickersShareText.
  ///
  /// In ru, this message translates to:
  /// **'Новый стикер в моей коллекции: «{name}». Сыграем в шахматы? {link}'**
  String stickersShareText(String name, String link);

  /// No description provided for @stickersShareFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не получилось поделиться. Попробуйте ещё раз.'**
  String get stickersShareFailed;

  /// No description provided for @tutorialTitle.
  ///
  /// In ru, this message translates to:
  /// **'Обучение'**
  String get tutorialTitle;

  /// No description provided for @tutorialPractice.
  ///
  /// In ru, this message translates to:
  /// **'Практика с «Новичком»'**
  String get tutorialPractice;

  /// No description provided for @tutorialPracticeNote.
  ///
  /// In ru, this message translates to:
  /// **'В практике подсказка покажет лучший ход. Пройдёте все уроки и получите три подсказки в подарок.'**
  String get tutorialPracticeNote;

  /// No description provided for @tutorialHintLine.
  ///
  /// In ru, this message translates to:
  /// **'Подсказка: {hint}'**
  String tutorialHintLine(String hint);

  /// No description provided for @tutorialNextLesson.
  ///
  /// In ru, this message translates to:
  /// **'Следующий урок'**
  String get tutorialNextLesson;

  /// No description provided for @tutorialDone.
  ///
  /// In ru, this message translates to:
  /// **'Готово'**
  String get tutorialDone;

  /// No description provided for @tutorialHint.
  ///
  /// In ru, this message translates to:
  /// **'Подсказка'**
  String get tutorialHint;

  /// No description provided for @tutorialNext.
  ///
  /// In ru, this message translates to:
  /// **'Далее'**
  String get tutorialNext;

  /// No description provided for @tutorialRetry.
  ///
  /// In ru, this message translates to:
  /// **'Заново'**
  String get tutorialRetry;

  /// No description provided for @puzzlesTitle.
  ///
  /// In ru, this message translates to:
  /// **'Задачи'**
  String get puzzlesTitle;

  /// No description provided for @puzzlesWhiteToMove.
  ///
  /// In ru, this message translates to:
  /// **'Ход белых. Найдите лучший ход.'**
  String get puzzlesWhiteToMove;

  /// No description provided for @puzzlesBlackToMove.
  ///
  /// In ru, this message translates to:
  /// **'Ход чёрных. Найдите лучший ход.'**
  String get puzzlesBlackToMove;

  /// No description provided for @puzzlesGood.
  ///
  /// In ru, this message translates to:
  /// **'Верно! Соперник отвечает — продолжайте.'**
  String get puzzlesGood;

  /// No description provided for @puzzlesShow.
  ///
  /// In ru, this message translates to:
  /// **'Показать ответ'**
  String get puzzlesShow;

  /// No description provided for @puzzlesThemeMate1.
  ///
  /// In ru, this message translates to:
  /// **'Мат в 1 ход'**
  String get puzzlesThemeMate1;

  /// No description provided for @puzzlesThemeMate2.
  ///
  /// In ru, this message translates to:
  /// **'Мат в 2 хода'**
  String get puzzlesThemeMate2;

  /// No description provided for @puzzlesThemeMate3.
  ///
  /// In ru, this message translates to:
  /// **'Мат в 3 хода'**
  String get puzzlesThemeMate3;

  /// No description provided for @puzzlesThemeMaterial.
  ///
  /// In ru, this message translates to:
  /// **'Выигрыш материала'**
  String get puzzlesThemeMaterial;

  /// No description provided for @puzzlesEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Задачи не загрузились. Попробуйте перезапустить приложение.'**
  String get puzzlesEmpty;

  /// No description provided for @puzzlesSolved.
  ///
  /// In ru, this message translates to:
  /// **'Верно! Задача решена.'**
  String get puzzlesSolved;

  /// No description provided for @puzzlesWrong.
  ///
  /// In ru, this message translates to:
  /// **'Есть ход сильнее — он показан стрелкой.'**
  String get puzzlesWrong;

  /// No description provided for @puzzlesPuzzleN.
  ///
  /// In ru, this message translates to:
  /// **'Задача {number}'**
  String puzzlesPuzzleN(int number);

  /// No description provided for @puzzlesCounter.
  ///
  /// In ru, this message translates to:
  /// **'{index} из {total}'**
  String puzzlesCounter(int index, int total);

  /// No description provided for @puzzlesNext.
  ///
  /// In ru, this message translates to:
  /// **'Следующая'**
  String get puzzlesNext;

  /// No description provided for @puzzlesRetry.
  ///
  /// In ru, this message translates to:
  /// **'Ещё раз'**
  String get puzzlesRetry;

  /// No description provided for @puzzlesSkip.
  ///
  /// In ru, this message translates to:
  /// **'Дальше'**
  String get puzzlesSkip;

  /// No description provided for @gameLevelNovice.
  ///
  /// In ru, this message translates to:
  /// **'Новичок'**
  String get gameLevelNovice;

  /// No description provided for @gameLevelAmateur.
  ///
  /// In ru, this message translates to:
  /// **'Любитель'**
  String get gameLevelAmateur;

  /// No description provided for @gameLevelMaster.
  ///
  /// In ru, this message translates to:
  /// **'Мастер'**
  String get gameLevelMaster;

  /// No description provided for @gameSideWhite.
  ///
  /// In ru, this message translates to:
  /// **'Белые'**
  String get gameSideWhite;

  /// No description provided for @gameSideBlack.
  ///
  /// In ru, this message translates to:
  /// **'Чёрные'**
  String get gameSideBlack;

  /// No description provided for @gameTurnWhite.
  ///
  /// In ru, this message translates to:
  /// **'Ход белых'**
  String get gameTurnWhite;

  /// No description provided for @gameTurnBlack.
  ///
  /// In ru, this message translates to:
  /// **'Ход чёрных'**
  String get gameTurnBlack;

  /// No description provided for @gameNoticeLastRoll.
  ///
  /// In ru, this message translates to:
  /// **'Право последнего броска'**
  String get gameNoticeLastRoll;

  /// No description provided for @gameNoticeNoMovesPass.
  ///
  /// In ru, this message translates to:
  /// **'Ходов нет — пропуск'**
  String get gameNoticeNoMovesPass;

  /// No description provided for @gameNoticeCannotMove.
  ///
  /// In ru, this message translates to:
  /// **'Этой фигурой сейчас не сходить'**
  String get gameNoticeCannotMove;

  /// No description provided for @gameNoticeOpponentNoMoves.
  ///
  /// In ru, this message translates to:
  /// **'У соперника нет ходов'**
  String get gameNoticeOpponentNoMoves;

  /// No description provided for @gameNoticeOpponentLastRoll.
  ///
  /// In ru, this message translates to:
  /// **'Соперник делает последний бросок'**
  String get gameNoticeOpponentLastRoll;

  /// No description provided for @gameHintsOutTitle.
  ///
  /// In ru, this message translates to:
  /// **'Подсказки закончились'**
  String get gameHintsOutTitle;

  /// No description provided for @gameHintsOutText.
  ///
  /// In ru, this message translates to:
  /// **'Посмотреть ролик и получить подсказку?'**
  String get gameHintsOutText;

  /// No description provided for @gameVideoFailed.
  ///
  /// In ru, this message translates to:
  /// **'Ролик не загрузился. Попробуйте позже.'**
  String get gameVideoFailed;

  /// No description provided for @gameNo.
  ///
  /// In ru, this message translates to:
  /// **'Нет'**
  String get gameNo;

  /// No description provided for @gameWatch.
  ///
  /// In ru, this message translates to:
  /// **'Смотреть'**
  String get gameWatch;

  /// No description provided for @gameRollHistory.
  ///
  /// In ru, this message translates to:
  /// **'История бросков'**
  String get gameRollHistory;

  /// No description provided for @gameTempo.
  ///
  /// In ru, this message translates to:
  /// **'Темп: {speed}'**
  String gameTempo(String speed);

  /// No description provided for @gameResign.
  ///
  /// In ru, this message translates to:
  /// **'Сдаться'**
  String get gameResign;

  /// No description provided for @gameResignTitle.
  ///
  /// In ru, this message translates to:
  /// **'Сдаться?'**
  String get gameResignTitle;

  /// No description provided for @gameResignDuo.
  ///
  /// In ru, this message translates to:
  /// **'{side} сдаются, победа достаётся сопернику.'**
  String gameResignDuo(String side);

  /// No description provided for @gameResignText.
  ///
  /// In ru, this message translates to:
  /// **'Партия засчитается как поражение.'**
  String get gameResignText;

  /// No description provided for @gameKeepPlaying.
  ///
  /// In ru, this message translates to:
  /// **'Играть дальше'**
  String get gameKeepPlaying;

  /// No description provided for @gameAbandonTitle.
  ///
  /// In ru, this message translates to:
  /// **'Начать новую партию?'**
  String get gameAbandonTitle;

  /// No description provided for @gameAbandonText.
  ///
  /// In ru, this message translates to:
  /// **'Незаконченная партия будет засчитана как поражение.'**
  String get gameAbandonText;

  /// No description provided for @gameAbandonDuoText.
  ///
  /// In ru, this message translates to:
  /// **'Незаконченная партия вдвоём будет удалена.'**
  String get gameAbandonDuoText;

  /// No description provided for @gameAbandonConfirm.
  ///
  /// In ru, this message translates to:
  /// **'Начать новую'**
  String get gameAbandonConfirm;

  /// No description provided for @gameAbandonCancel.
  ///
  /// In ru, this message translates to:
  /// **'Отмена'**
  String get gameAbandonCancel;

  /// No description provided for @gameToMenu.
  ///
  /// In ru, this message translates to:
  /// **'В меню'**
  String get gameToMenu;

  /// No description provided for @gameClassicPieces.
  ///
  /// In ru, this message translates to:
  /// **'Классические фигуры'**
  String get gameClassicPieces;

  /// No description provided for @gameMatchMenu.
  ///
  /// In ru, this message translates to:
  /// **'Меню партии'**
  String get gameMatchMenu;

  /// No description provided for @gameNameShort.
  ///
  /// In ru, this message translates to:
  /// **'{name} · короткие'**
  String gameNameShort(String name);

  /// No description provided for @gameYou.
  ///
  /// In ru, this message translates to:
  /// **'Вы'**
  String get gameYou;

  /// No description provided for @gameMovePlayed.
  ///
  /// In ru, this message translates to:
  /// **'Ход сделан. Нажмите «Готово» или отмените'**
  String get gameMovePlayed;

  /// No description provided for @gamePickPoint.
  ///
  /// In ru, this message translates to:
  /// **'Выберите пункт'**
  String get gamePickPoint;

  /// No description provided for @gameOpponentMoving.
  ///
  /// In ru, this message translates to:
  /// **'Соперник ходит…'**
  String get gameOpponentMoving;

  /// No description provided for @gameRoll.
  ///
  /// In ru, this message translates to:
  /// **'Бросить'**
  String get gameRoll;

  /// No description provided for @gameUndo.
  ///
  /// In ru, this message translates to:
  /// **'Отменить'**
  String get gameUndo;

  /// No description provided for @gameHint.
  ///
  /// In ru, this message translates to:
  /// **'Подсказка'**
  String get gameHint;

  /// No description provided for @gameHintDotCount.
  ///
  /// In ru, this message translates to:
  /// **'Подсказка · {count}'**
  String gameHintDotCount(int count);

  /// No description provided for @gameHintCount.
  ///
  /// In ru, this message translates to:
  /// **'Подсказка {count}'**
  String gameHintCount(int count);

  /// No description provided for @gameDone.
  ///
  /// In ru, this message translates to:
  /// **'Готово'**
  String get gameDone;

  /// No description provided for @gameOpeningTitle.
  ///
  /// In ru, this message translates to:
  /// **'Розыгрыш первого хода'**
  String get gameOpeningTitle;

  /// No description provided for @gameYouFirst.
  ///
  /// In ru, this message translates to:
  /// **'Вы играете белыми и ходите первым'**
  String get gameYouFirst;

  /// No description provided for @gameOpponentFirst.
  ///
  /// In ru, this message translates to:
  /// **'Соперник играет белыми и ходит первым'**
  String get gameOpponentFirst;

  /// No description provided for @gameDraw.
  ///
  /// In ru, this message translates to:
  /// **'Ничья'**
  String get gameDraw;

  /// No description provided for @gameSideWon.
  ///
  /// In ru, this message translates to:
  /// **'{side} победили!'**
  String gameSideWon(String side);

  /// No description provided for @gameWin.
  ///
  /// In ru, this message translates to:
  /// **'Победа!'**
  String get gameWin;

  /// No description provided for @gameLoss.
  ///
  /// In ru, this message translates to:
  /// **'Поражение'**
  String get gameLoss;

  /// No description provided for @gameDrawNote.
  ///
  /// In ru, this message translates to:
  /// **'Очки поровну'**
  String get gameDrawNote;

  /// No description provided for @gamePoints.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} очко} few{{count} очка} many{{count} очков} other{{count} очка}}'**
  String gamePoints(int count);

  /// No description provided for @gameWinStreak.
  ///
  /// In ru, this message translates to:
  /// **'Серия побед: {count}'**
  String gameWinStreak(int count);

  /// No description provided for @gameTournamentProgress.
  ///
  /// In ru, this message translates to:
  /// **'Турнир недели: {wins} из {played} (нужно {need})'**
  String gameTournamentProgress(int wins, int played, int need);

  /// No description provided for @gameNextGame.
  ///
  /// In ru, this message translates to:
  /// **'Следующая партия'**
  String get gameNextGame;

  /// No description provided for @gameAnotherGame.
  ///
  /// In ru, this message translates to:
  /// **'Ещё партия'**
  String get gameAnotherGame;

  /// No description provided for @gameVariantMove.
  ///
  /// In ru, this message translates to:
  /// **'{variant} · ход {number}'**
  String gameVariantMove(String variant, int number);

  /// No description provided for @gameStatusMoving.
  ///
  /// In ru, this message translates to:
  /// **'ходит…'**
  String get gameStatusMoving;

  /// No description provided for @gameStatusYourTurn.
  ///
  /// In ru, this message translates to:
  /// **'ваш ход'**
  String get gameStatusYourTurn;

  /// No description provided for @gameRecentRolls.
  ///
  /// In ru, this message translates to:
  /// **'ПОСЛЕДНИЕ БРОСКИ'**
  String get gameRecentRolls;

  /// No description provided for @gameBorneOff.
  ///
  /// In ru, this message translates to:
  /// **'выведено {count} из 15'**
  String gameBorneOff(int count);

  /// No description provided for @gameLeftToPlay.
  ///
  /// In ru, this message translates to:
  /// **'Осталось сыграть'**
  String get gameLeftToPlay;

  /// No description provided for @gameWaiting.
  ///
  /// In ru, this message translates to:
  /// **'ждут хода'**
  String get gameWaiting;

  /// No description provided for @gameOpeningReroll.
  ///
  /// In ru, this message translates to:
  /// **'Бросаем ещё раз…'**
  String get gameOpeningReroll;

  /// No description provided for @gameOpeningTie.
  ///
  /// In ru, this message translates to:
  /// **'Поровну — перебрасываем'**
  String get gameOpeningTie;

  /// No description provided for @gameOpeningStart.
  ///
  /// In ru, this message translates to:
  /// **'Начать партию'**
  String get gameOpeningStart;

  /// No description provided for @menuTitle.
  ///
  /// In ru, this message translates to:
  /// **'Шахматы'**
  String get menuTitle;

  /// No description provided for @menuSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'с компьютером и вдвоём · без интернета'**
  String get menuSubtitle;

  /// No description provided for @menuSettings.
  ///
  /// In ru, this message translates to:
  /// **'Настройки'**
  String get menuSettings;

  /// No description provided for @menuFirstTimeTitle.
  ///
  /// In ru, this message translates to:
  /// **'Впервые в шахматах?'**
  String get menuFirstTimeTitle;

  /// No description provided for @menuFirstTimeBody.
  ///
  /// In ru, this message translates to:
  /// **'Обучение на 5 минут, с заданиями на доске'**
  String get menuFirstTimeBody;

  /// No description provided for @menuContinueGame.
  ///
  /// In ru, this message translates to:
  /// **'Продолжить партию'**
  String get menuContinueGame;

  /// No description provided for @menuNewGame.
  ///
  /// In ru, this message translates to:
  /// **'Новая партия'**
  String get menuNewGame;

  /// No description provided for @menuPlay.
  ///
  /// In ru, this message translates to:
  /// **'Играть'**
  String get menuPlay;

  /// No description provided for @menuContinueDuo.
  ///
  /// In ru, this message translates to:
  /// **'Продолжить партию вдвоём'**
  String get menuContinueDuo;

  /// No description provided for @menuTutorial.
  ///
  /// In ru, this message translates to:
  /// **'Обучение'**
  String get menuTutorial;

  /// No description provided for @menuTutorialDone.
  ///
  /// In ru, this message translates to:
  /// **'Пройдено'**
  String get menuTutorialDone;

  /// No description provided for @menuTutorialLessons.
  ///
  /// In ru, this message translates to:
  /// **'Уроков: {count}'**
  String menuTutorialLessons(int count);

  /// No description provided for @menuPuzzles.
  ///
  /// In ru, this message translates to:
  /// **'Задачи'**
  String get menuPuzzles;

  /// No description provided for @menuPuzzlesSolved.
  ///
  /// In ru, this message translates to:
  /// **'Решено: {count}'**
  String menuPuzzlesSolved(int count);

  /// No description provided for @menuTournament.
  ///
  /// In ru, this message translates to:
  /// **'Турнир недели'**
  String get menuTournament;

  /// No description provided for @menuStyles.
  ///
  /// In ru, this message translates to:
  /// **'Коллекция'**
  String get menuStyles;

  /// No description provided for @menuStylesCount.
  ///
  /// In ru, this message translates to:
  /// **'{owned} из {total}'**
  String menuStylesCount(int owned, int total);

  /// No description provided for @menuStats.
  ///
  /// In ru, this message translates to:
  /// **'Статистика'**
  String get menuStats;

  /// No description provided for @menuRating.
  ///
  /// In ru, this message translates to:
  /// **'Рейтинг {rating}'**
  String menuRating(int rating);

  /// No description provided for @menuRules.
  ///
  /// In ru, this message translates to:
  /// **'Правила'**
  String get menuRules;

  /// No description provided for @menuRulesSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'И словарь терминов'**
  String get menuRulesSubtitle;

  /// No description provided for @menuDailyWaiting.
  ///
  /// In ru, this message translates to:
  /// **'Награда дня {day} из 7 ждёт'**
  String menuDailyWaiting(int day);

  /// No description provided for @menuTipOfDay.
  ///
  /// In ru, this message translates to:
  /// **'Совет дня'**
  String get menuTipOfDay;

  /// No description provided for @menuTournamentNewWeek.
  ///
  /// In ru, this message translates to:
  /// **'Новая неделя'**
  String get menuTournamentNewWeek;

  /// No description provided for @menuTournamentWon.
  ///
  /// In ru, this message translates to:
  /// **'Выигран'**
  String get menuTournamentWon;

  /// No description provided for @menuTournamentClaim.
  ///
  /// In ru, this message translates to:
  /// **'Заберите приз'**
  String get menuTournamentClaim;

  /// No description provided for @menuTournamentFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось'**
  String get menuTournamentFailed;

  /// No description provided for @menuTournamentProgress.
  ///
  /// In ru, this message translates to:
  /// **'{wins} из {played}'**
  String menuTournamentProgress(int wins, int played);

  /// No description provided for @menuLevelNovice.
  ///
  /// In ru, this message translates to:
  /// **'Новичок'**
  String get menuLevelNovice;

  /// No description provided for @menuLevelAmateur.
  ///
  /// In ru, this message translates to:
  /// **'Любитель'**
  String get menuLevelAmateur;

  /// No description provided for @menuLevelMaster.
  ///
  /// In ru, this message translates to:
  /// **'Мастер'**
  String get menuLevelMaster;

  /// No description provided for @menuLevelNoviceAbout.
  ///
  /// In ru, this message translates to:
  /// **'Часто ошибается. Для первых партий.'**
  String get menuLevelNoviceAbout;

  /// No description provided for @menuLevelAmateurAbout.
  ///
  /// In ru, this message translates to:
  /// **'Видит простые угрозы. Играет крепко.'**
  String get menuLevelAmateurAbout;

  /// No description provided for @menuLevelMasterAbout.
  ///
  /// In ru, this message translates to:
  /// **'Играет как сильный разрядник. Поблажек не даёт.'**
  String get menuLevelMasterAbout;

  /// No description provided for @menuModeLong.
  ///
  /// In ru, this message translates to:
  /// **'Длинные'**
  String get menuModeLong;

  /// No description provided for @menuModeShort.
  ///
  /// In ru, this message translates to:
  /// **'Короткие'**
  String get menuModeShort;

  /// No description provided for @menuDuo.
  ///
  /// In ru, this message translates to:
  /// **'Вдвоём'**
  String get menuDuo;

  /// No description provided for @menuDuoAbout.
  ///
  /// In ru, this message translates to:
  /// **'На одном устройстве, по очереди. Без рейтинга.'**
  String get menuDuoAbout;

  /// No description provided for @playTitle.
  ///
  /// In ru, this message translates to:
  /// **'Играть'**
  String get playTitle;

  /// No description provided for @playSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'С компьютером или вдвоём, без интернета'**
  String get playSubtitle;

  /// No description provided for @playRating.
  ///
  /// In ru, this message translates to:
  /// **'Рейтинг'**
  String get playRating;

  /// No description provided for @playStreak.
  ///
  /// In ru, this message translates to:
  /// **'Серия'**
  String get playStreak;

  /// No description provided for @playStart.
  ///
  /// In ru, this message translates to:
  /// **'Начать партию'**
  String get playStart;

  /// No description provided for @playDuoFirstMove.
  ///
  /// In ru, this message translates to:
  /// **'Белые ходят первыми. Договоритесь, кто играет белыми'**
  String get playDuoFirstMove;

  /// No description provided for @playFirstMove.
  ///
  /// In ru, this message translates to:
  /// **'Белые ходят первыми'**
  String get playFirstMove;

  /// No description provided for @playSavedHeader.
  ///
  /// In ru, this message translates to:
  /// **'НЕЗАКОНЧЕННАЯ ПАРТИЯ'**
  String get playSavedHeader;

  /// No description provided for @playSavedMove.
  ///
  /// In ru, this message translates to:
  /// **'ход {n}'**
  String playSavedMove(int n);

  /// No description provided for @playSavedLong.
  ///
  /// In ru, this message translates to:
  /// **'длинные'**
  String get playSavedLong;

  /// No description provided for @playSavedShort.
  ///
  /// In ru, this message translates to:
  /// **'короткие'**
  String get playSavedShort;

  /// No description provided for @playContinue.
  ///
  /// In ru, this message translates to:
  /// **'Продолжить'**
  String get playContinue;

  /// No description provided for @playDailyTitle.
  ///
  /// In ru, this message translates to:
  /// **'Награда дня · {day} из 7'**
  String playDailyTitle(int day);

  /// No description provided for @playDailyClaimed.
  ///
  /// In ru, this message translates to:
  /// **'Награда дня получена'**
  String get playDailyClaimed;

  /// No description provided for @playDailyClaim.
  ///
  /// In ru, this message translates to:
  /// **'Забрать'**
  String get playDailyClaim;

  /// No description provided for @navPlay.
  ///
  /// In ru, this message translates to:
  /// **'Играть'**
  String get navPlay;

  /// No description provided for @navTutorial.
  ///
  /// In ru, this message translates to:
  /// **'Обучение'**
  String get navTutorial;

  /// No description provided for @navPuzzles.
  ///
  /// In ru, this message translates to:
  /// **'Задачи'**
  String get navPuzzles;

  /// No description provided for @navTournament.
  ///
  /// In ru, this message translates to:
  /// **'Турнир недели'**
  String get navTournament;

  /// No description provided for @navStyles.
  ///
  /// In ru, this message translates to:
  /// **'Коллекция'**
  String get navStyles;

  /// No description provided for @navStats.
  ///
  /// In ru, this message translates to:
  /// **'Статистика'**
  String get navStats;

  /// No description provided for @navRules.
  ///
  /// In ru, this message translates to:
  /// **'Правила'**
  String get navRules;

  /// No description provided for @navSettings.
  ///
  /// In ru, this message translates to:
  /// **'Настройки'**
  String get navSettings;

  /// No description provided for @navBackToMenu.
  ///
  /// In ru, this message translates to:
  /// **'В меню'**
  String get navBackToMenu;

  /// No description provided for @navToastAchievement.
  ///
  /// In ru, this message translates to:
  /// **'Достижение: {name}'**
  String navToastAchievement(String name);

  /// No description provided for @navToastStyle.
  ///
  /// In ru, this message translates to:
  /// **'Новое в коллекции: {name}'**
  String navToastStyle(String name);

  /// No description provided for @navToastHints.
  ///
  /// In ru, this message translates to:
  /// **'Подсказки: +{count}'**
  String navToastHints(int count);

  /// No description provided for @tournamentTitle.
  ///
  /// In ru, this message translates to:
  /// **'Турнир недели'**
  String get tournamentTitle;

  /// No description provided for @tournamentAbout.
  ///
  /// In ru, this message translates to:
  /// **'Пять партий против «Мастера». Выиграйте три и получите награду в коллекцию: за первый турнир доску «Янтарь», за следующий салют победы. Когда всё это уже открыто, наградой будут пять подсказок.'**
  String get tournamentAbout;

  /// No description provided for @tournamentDaysLeft.
  ///
  /// In ru, this message translates to:
  /// **'До конца недели: {count, plural, one{{count} день} few{{count} дня} many{{count} дней} other{{count} дня}}'**
  String tournamentDaysLeft(int count);

  /// No description provided for @tournamentClaim.
  ///
  /// In ru, this message translates to:
  /// **'Забрать приз'**
  String get tournamentClaim;

  /// No description provided for @tournamentWon.
  ///
  /// In ru, this message translates to:
  /// **'Турнир выигран. Новый — с понедельника.'**
  String get tournamentWon;

  /// No description provided for @tournamentLost.
  ///
  /// In ru, this message translates to:
  /// **'В этот раз не вышло. Новый турнир — с понедельника.'**
  String get tournamentLost;

  /// No description provided for @tournamentContinue.
  ///
  /// In ru, this message translates to:
  /// **'Продолжить партию'**
  String get tournamentContinue;

  /// No description provided for @tournamentGameOf.
  ///
  /// In ru, this message translates to:
  /// **'Партия {n} из {total}'**
  String tournamentGameOf(int n, int total);

  /// No description provided for @tournamentNote.
  ///
  /// In ru, this message translates to:
  /// **'Турнир не мешает обычной игре: незаконченная обычная партия дождётся вас в меню.'**
  String get tournamentNote;

  /// No description provided for @statsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Статистика'**
  String get statsTitle;

  /// No description provided for @statsRating.
  ///
  /// In ru, this message translates to:
  /// **'Рейтинг'**
  String get statsRating;

  /// No description provided for @statsGames.
  ///
  /// In ru, this message translates to:
  /// **'Партий'**
  String get statsGames;

  /// No description provided for @statsWinRate.
  ///
  /// In ru, this message translates to:
  /// **'Побед'**
  String get statsWinRate;

  /// No description provided for @statsStreak.
  ///
  /// In ru, this message translates to:
  /// **'Серия'**
  String get statsStreak;

  /// No description provided for @statsBestStreak.
  ///
  /// In ru, this message translates to:
  /// **'Лучшая серия'**
  String get statsBestStreak;

  /// No description provided for @statsHints.
  ///
  /// In ru, this message translates to:
  /// **'Подсказок'**
  String get statsHints;

  /// No description provided for @statsByLevel.
  ///
  /// In ru, this message translates to:
  /// **'По уровням'**
  String get statsByLevel;

  /// No description provided for @statsWins.
  ///
  /// In ru, this message translates to:
  /// **'побед'**
  String get statsWins;

  /// No description provided for @statsLosses.
  ///
  /// In ru, this message translates to:
  /// **'пораж.'**
  String get statsLosses;

  /// No description provided for @statsMars.
  ///
  /// In ru, this message translates to:
  /// **'матов'**
  String get statsMars;

  /// No description provided for @statsPoints.
  ///
  /// In ru, this message translates to:
  /// **'очки'**
  String get statsPoints;

  /// No description provided for @statsDraws.
  ///
  /// In ru, this message translates to:
  /// **'ничьи'**
  String get statsDraws;

  /// No description provided for @statsAchievements.
  ///
  /// In ru, this message translates to:
  /// **'Достижения · {earned} из {total}'**
  String statsAchievements(int earned, int total);

  /// No description provided for @statsSecret.
  ///
  /// In ru, this message translates to:
  /// **'Секретное достижение'**
  String get statsSecret;

  /// No description provided for @statsSecretHint.
  ///
  /// In ru, this message translates to:
  /// **'Откроется само'**
  String get statsSecretHint;

  /// No description provided for @settingsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Настройки'**
  String get settingsTitle;

  /// No description provided for @settingsGroupGame.
  ///
  /// In ru, this message translates to:
  /// **'Партия'**
  String get settingsGroupGame;

  /// No description provided for @settingsGroupLook.
  ///
  /// In ru, this message translates to:
  /// **'Звук и вид'**
  String get settingsGroupLook;

  /// No description provided for @settingsGroupAbout.
  ///
  /// In ru, this message translates to:
  /// **'О приложении'**
  String get settingsGroupAbout;

  /// No description provided for @settingsAnimationSpeed.
  ///
  /// In ru, this message translates to:
  /// **'Темп анимаций'**
  String get settingsAnimationSpeed;

  /// No description provided for @settingsAutoConfirm.
  ///
  /// In ru, this message translates to:
  /// **'Передавать ход сразу'**
  String get settingsAutoConfirm;

  /// No description provided for @settingsAutoConfirmHint.
  ///
  /// In ru, this message translates to:
  /// **'Без кнопки «Готово». Переиграть ход будет нельзя.'**
  String get settingsAutoConfirmHint;

  /// No description provided for @settingsShowLastMove.
  ///
  /// In ru, this message translates to:
  /// **'Подсвечивать последний ход'**
  String get settingsShowLastMove;

  /// No description provided for @settingsPipCountHint.
  ///
  /// In ru, this message translates to:
  /// **'Сколько осталось пройти каждому'**
  String get settingsPipCountHint;

  /// No description provided for @settingsHeadDoublesHint.
  ///
  /// In ru, this message translates to:
  /// **'6-6, 4-4 и 3-3 на самом первом броске'**
  String get settingsHeadDoublesHint;

  /// No description provided for @settingsHeadDoubles33.
  ///
  /// In ru, this message translates to:
  /// **'Включая 3-3'**
  String get settingsHeadDoubles33;

  /// No description provided for @settingsHeadDoubles33Hint.
  ///
  /// In ru, this message translates to:
  /// **'По некоторым правилам исключение только для 6-6 и 4-4'**
  String get settingsHeadDoubles33Hint;

  /// No description provided for @settingsBlockRule.
  ///
  /// In ru, this message translates to:
  /// **'Запрет забора'**
  String get settingsBlockRule;

  /// No description provided for @settingsBlockEachStep.
  ///
  /// In ru, this message translates to:
  /// **'Запрет забора на каждом шаге'**
  String get settingsBlockEachStep;

  /// No description provided for @settingsBlockEachStepHint.
  ///
  /// In ru, this message translates to:
  /// **'Запрещённый блок нельзя строить даже на промежуточном шаге хода'**
  String get settingsBlockEachStepHint;

  /// No description provided for @settingsLastRoll.
  ///
  /// In ru, this message translates to:
  /// **'Право последнего броска'**
  String get settingsLastRoll;

  /// No description provided for @settingsLastRollHint.
  ///
  /// In ru, this message translates to:
  /// **'По правилам Федерации. Возможна ничья'**
  String get settingsLastRollHint;

  /// No description provided for @settingsRulesLink.
  ///
  /// In ru, this message translates to:
  /// **'Правила игры'**
  String get settingsRulesLink;

  /// No description provided for @settingsRulesNextGame.
  ///
  /// In ru, this message translates to:
  /// **'Изменения правил действуют со следующей партии.'**
  String get settingsRulesNextGame;

  /// No description provided for @settingsLanguage.
  ///
  /// In ru, this message translates to:
  /// **'Язык'**
  String get settingsLanguage;

  /// No description provided for @settingsLanguageSystem.
  ///
  /// In ru, this message translates to:
  /// **'Как в системе'**
  String get settingsLanguageSystem;

  /// No description provided for @settingsSound.
  ///
  /// In ru, this message translates to:
  /// **'Звуки'**
  String get settingsSound;

  /// No description provided for @settingsHaptics.
  ///
  /// In ru, this message translates to:
  /// **'Вибрация'**
  String get settingsHaptics;

  /// No description provided for @settingsReduceMotion.
  ///
  /// In ru, this message translates to:
  /// **'Уменьшить движение'**
  String get settingsReduceMotion;

  /// No description provided for @settingsReduceMotionHint.
  ///
  /// In ru, this message translates to:
  /// **'Короче анимации, без дуг и частиц'**
  String get settingsReduceMotionHint;

  /// No description provided for @settingsLargeUi.
  ///
  /// In ru, this message translates to:
  /// **'Крупный интерфейс'**
  String get settingsLargeUi;

  /// No description provided for @settingsLargeUiHint.
  ///
  /// In ru, this message translates to:
  /// **'Кнопки и текст крупнее'**
  String get settingsLargeUiHint;

  /// No description provided for @settingsAnalytics.
  ///
  /// In ru, this message translates to:
  /// **'Анонимная статистика'**
  String get settingsAnalytics;

  /// No description provided for @settingsAnalyticsHint.
  ///
  /// In ru, this message translates to:
  /// **'Помогает понять, что улучшить. Без имени и переписки.'**
  String get settingsAnalyticsHint;

  /// No description provided for @settingsRateApp.
  ///
  /// In ru, this message translates to:
  /// **'Оценить в {store}'**
  String settingsRateApp(String store);

  /// No description provided for @settingsPrivacyPolicy.
  ///
  /// In ru, this message translates to:
  /// **'Политика конфиденциальности'**
  String get settingsPrivacyPolicy;

  /// No description provided for @settingsWriteUs.
  ///
  /// In ru, this message translates to:
  /// **'Написать разработчику'**
  String get settingsWriteUs;

  /// No description provided for @settingsEmailCopied.
  ///
  /// In ru, this message translates to:
  /// **'Адрес скопирован'**
  String get settingsEmailCopied;

  /// No description provided for @settingsLicenses.
  ///
  /// In ru, this message translates to:
  /// **'Лицензии'**
  String get settingsLicenses;

  /// No description provided for @settingsVersion.
  ///
  /// In ru, this message translates to:
  /// **'Версия'**
  String get settingsVersion;

  /// No description provided for @settingsNoMoney.
  ///
  /// In ru, this message translates to:
  /// **'Игра без денег: ставок и денежных призов нет.'**
  String get settingsNoMoney;

  /// No description provided for @settingsSecretOn.
  ///
  /// In ru, this message translates to:
  /// **'Готово'**
  String get settingsSecretOn;

  /// No description provided for @settingsSecretOff.
  ///
  /// In ru, this message translates to:
  /// **'Отменено'**
  String get settingsSecretOff;

  /// No description provided for @rulesTitle.
  ///
  /// In ru, this message translates to:
  /// **'Правила'**
  String get rulesTitle;

  /// No description provided for @rulesTabRules.
  ///
  /// In ru, this message translates to:
  /// **'Правила'**
  String get rulesTabRules;

  /// No description provided for @rulesTabGlossary.
  ///
  /// In ru, this message translates to:
  /// **'Словарь'**
  String get rulesTabGlossary;

  /// No description provided for @rulesSearch.
  ///
  /// In ru, this message translates to:
  /// **'Найти термин'**
  String get rulesSearch;

  /// No description provided for @rulesNothingFound.
  ///
  /// In ru, this message translates to:
  /// **'Ничего не нашлось'**
  String get rulesNothingFound;

  /// No description provided for @rulesScopeLong.
  ///
  /// In ru, this message translates to:
  /// **'длинные'**
  String get rulesScopeLong;

  /// No description provided for @rulesScopeShort.
  ///
  /// In ru, this message translates to:
  /// **'короткие'**
  String get rulesScopeShort;

  /// No description provided for @settingsNotifications.
  ///
  /// In ru, this message translates to:
  /// **'Напоминания'**
  String get settingsNotifications;

  /// No description provided for @settingsNotificationsHint.
  ///
  /// In ru, this message translates to:
  /// **'Награда дня, турнир недели и незаконченная партия. Не чаще раза в день.'**
  String get settingsNotificationsHint;

  /// No description provided for @settingsNotificationsDenied.
  ///
  /// In ru, this message translates to:
  /// **'Уведомления запрещены в настройках системы'**
  String get settingsNotificationsDenied;

  /// No description provided for @notifChannelName.
  ///
  /// In ru, this message translates to:
  /// **'Напоминания'**
  String get notifChannelName;

  /// No description provided for @notifChannelDescription.
  ///
  /// In ru, this message translates to:
  /// **'Награда дня, турнир недели и незаконченные партии'**
  String get notifChannelDescription;

  /// No description provided for @remindDailyTitle.
  ///
  /// In ru, this message translates to:
  /// **'Награда дня ждёт'**
  String get remindDailyTitle;

  /// No description provided for @remindDailyBody.
  ///
  /// In ru, this message translates to:
  /// **'Сегодня {day}-й день серии. Загляните, чтобы неделя не началась заново.'**
  String remindDailyBody(int day);

  /// No description provided for @remindTournamentTitle.
  ///
  /// In ru, this message translates to:
  /// **'Турнир недели заканчивается'**
  String get remindTournamentTitle;

  /// No description provided for @remindTournamentBody.
  ///
  /// In ru, this message translates to:
  /// **'{wins, plural, one{Нужна ещё {wins} победа} few{Нужно ещё {wins} победы} many{Нужно ещё {wins} побед} other{Нужно ещё {wins} победы}}, партий осталось: {games}. Сегодня последний день.'**
  String remindTournamentBody(int wins, int games);

  /// No description provided for @remindUnfinishedTitle.
  ///
  /// In ru, this message translates to:
  /// **'Партия ждёт'**
  String get remindUnfinishedTitle;

  /// No description provided for @remindUnfinishedBody.
  ///
  /// In ru, this message translates to:
  /// **'Вы остановились на середине. Доиграем?'**
  String get remindUnfinishedBody;

  /// No description provided for @remindComebackTitle.
  ///
  /// In ru, this message translates to:
  /// **'Фигуры заскучали'**
  String get remindComebackTitle;

  /// No description provided for @remindComebackBody.
  ///
  /// In ru, this message translates to:
  /// **'Сыграйте партию — «Мастер» давно не проигрывал.'**
  String get remindComebackBody;

  /// No description provided for @gameNoticeCheck.
  ///
  /// In ru, this message translates to:
  /// **'Шах!'**
  String get gameNoticeCheck;

  /// No description provided for @gameNoticeOpponentCheck.
  ///
  /// In ru, this message translates to:
  /// **'Шах сопернику'**
  String get gameNoticeOpponentCheck;

  /// No description provided for @gameNoticeMustAnswerCheck.
  ///
  /// In ru, this message translates to:
  /// **'Король под шахом — сначала защитите его'**
  String get gameNoticeMustAnswerCheck;

  /// No description provided for @gamePickPiece.
  ///
  /// In ru, this message translates to:
  /// **'Выберите фигуру'**
  String get gamePickPiece;

  /// No description provided for @gamePickSquare.
  ///
  /// In ru, this message translates to:
  /// **'Куда пойти?'**
  String get gamePickSquare;

  /// No description provided for @gameMoves.
  ///
  /// In ru, this message translates to:
  /// **'Ходы партии'**
  String get gameMoves;

  /// No description provided for @gameNoMovesYet.
  ///
  /// In ru, this message translates to:
  /// **'Ходов пока нет'**
  String get gameNoMovesYet;

  /// No description provided for @gamePromoteTitle.
  ///
  /// In ru, this message translates to:
  /// **'Пешка становится…'**
  String get gamePromoteTitle;

  /// No description provided for @gameWinMate.
  ///
  /// In ru, this message translates to:
  /// **'Мат! Победа'**
  String get gameWinMate;

  /// No description provided for @gameWinResign.
  ///
  /// In ru, this message translates to:
  /// **'Соперник сдался'**
  String get gameWinResign;

  /// No description provided for @gameLossMate.
  ///
  /// In ru, this message translates to:
  /// **'Мат. Поражение'**
  String get gameLossMate;

  /// No description provided for @gameDrawStalemate.
  ///
  /// In ru, this message translates to:
  /// **'Пат — ничья'**
  String get gameDrawStalemate;

  /// No description provided for @gameDrawRepetition.
  ///
  /// In ru, this message translates to:
  /// **'Позиция повторилась трижды — ничья'**
  String get gameDrawRepetition;

  /// No description provided for @gameDrawFifty.
  ///
  /// In ru, this message translates to:
  /// **'50 ходов без взятий — ничья'**
  String get gameDrawFifty;

  /// No description provided for @gameDrawMaterial.
  ///
  /// In ru, this message translates to:
  /// **'Мата не поставить — ничья'**
  String get gameDrawMaterial;

  /// No description provided for @gameVariantChess.
  ///
  /// In ru, this message translates to:
  /// **'Шахматы'**
  String get gameVariantChess;

  /// No description provided for @gameYouPlayWhite.
  ///
  /// In ru, this message translates to:
  /// **'Вы играете белыми'**
  String get gameYouPlayWhite;

  /// No description provided for @gameYouPlayBlack.
  ///
  /// In ru, this message translates to:
  /// **'Вы играете чёрными'**
  String get gameYouPlayBlack;

  /// No description provided for @drawPick.
  ///
  /// In ru, this message translates to:
  /// **'Под одной карточкой белая пешка, под другой чёрная. Откройте любую.'**
  String get drawPick;

  /// No description provided for @drawWhite.
  ///
  /// In ru, this message translates to:
  /// **'Белая! Вы играете белыми и ходите первым.'**
  String get drawWhite;

  /// No description provided for @drawBlack.
  ///
  /// In ru, this message translates to:
  /// **'Чёрная. Вы играете чёрными, первым ходит соперник.'**
  String get drawBlack;

  /// No description provided for @drawPlay.
  ///
  /// In ru, this message translates to:
  /// **'Играть'**
  String get drawPlay;

  /// No description provided for @drawLeft.
  ///
  /// In ru, this message translates to:
  /// **'Левая карточка'**
  String get drawLeft;

  /// No description provided for @drawRight.
  ///
  /// In ru, this message translates to:
  /// **'Правая карточка'**
  String get drawRight;

  /// No description provided for @menuSideWhite.
  ///
  /// In ru, this message translates to:
  /// **'Белыми'**
  String get menuSideWhite;

  /// No description provided for @menuSideRandom.
  ///
  /// In ru, this message translates to:
  /// **'Жребий'**
  String get menuSideRandom;

  /// No description provided for @menuSideBlack.
  ///
  /// In ru, this message translates to:
  /// **'Чёрными'**
  String get menuSideBlack;

  /// No description provided for @menuSideWhiteAbout.
  ///
  /// In ru, this message translates to:
  /// **'Вы ходите первыми.'**
  String get menuSideWhiteAbout;

  /// No description provided for @menuSideRandomAbout.
  ///
  /// In ru, this message translates to:
  /// **'Перед партией — жребий: откройте карточку с пешкой.'**
  String get menuSideRandomAbout;

  /// No description provided for @menuSideBlackAbout.
  ///
  /// In ru, this message translates to:
  /// **'Компьютер ходит первым.'**
  String get menuSideBlackAbout;

  /// No description provided for @settingsCoordinates.
  ///
  /// In ru, this message translates to:
  /// **'Буквы и цифры на доске'**
  String get settingsCoordinates;

  /// No description provided for @settingsBattle.
  ///
  /// In ru, this message translates to:
  /// **'Анимация боя'**
  String get settingsBattle;

  /// No description provided for @settingsBattleHint.
  ///
  /// In ru, this message translates to:
  /// **'Армии персонажей: при взятии — схватка над доской'**
  String get settingsBattleHint;

  /// No description provided for @settingsGroupRules.
  ///
  /// In ru, this message translates to:
  /// **'Правила'**
  String get settingsGroupRules;

  /// No description provided for @collectionTabPacks.
  ///
  /// In ru, this message translates to:
  /// **'Наборы'**
  String get collectionTabPacks;

  /// No description provided for @collectionUnlockStore.
  ///
  /// In ru, this message translates to:
  /// **'Набор оформления'**
  String get collectionUnlockStore;

  /// No description provided for @collectionUnlockPack.
  ///
  /// In ru, this message translates to:
  /// **'Входит в набор «{name}»'**
  String collectionUnlockPack(String name);

  /// No description provided for @packChosen.
  ///
  /// In ru, this message translates to:
  /// **'Выбран'**
  String get packChosen;

  /// No description provided for @packModified.
  ///
  /// In ru, this message translates to:
  /// **'изменён'**
  String get packModified;

  /// No description provided for @packApply.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать набор'**
  String get packApply;

  /// No description provided for @packRestore.
  ///
  /// In ru, this message translates to:
  /// **'Вернуть набор'**
  String get packRestore;

  /// No description provided for @packWatch.
  ///
  /// In ru, this message translates to:
  /// **'Ролик {done} из {need}'**
  String packWatch(int done, int need);

  /// No description provided for @packIncludes.
  ///
  /// In ru, this message translates to:
  /// **'В набор входит'**
  String get packIncludes;

  /// No description provided for @packSoon.
  ///
  /// In ru, this message translates to:
  /// **'Скоро новый набор'**
  String get packSoon;

  /// No description provided for @packOwned.
  ///
  /// In ru, this message translates to:
  /// **'Открыт'**
  String get packOwned;

  /// No description provided for @packTitle.
  ///
  /// In ru, this message translates to:
  /// **'Набор'**
  String get packTitle;

  /// No description provided for @rulesNotationTitle.
  ///
  /// In ru, this message translates to:
  /// **'Запись ходов'**
  String get rulesNotationTitle;

  /// No description provided for @rulesNotationIntro.
  ///
  /// In ru, this message translates to:
  /// **'Так ходы записаны в списке ходов партии. Буква — фигура, потом поле, куда она пошла; номер — пара ходов белых и чёрных.'**
  String get rulesNotationIntro;

  /// No description provided for @stickersNardyText.
  ///
  /// In ru, this message translates to:
  /// **'Любишь ставить мат? Попробуй Нарды — там тоже всё решает расчёт, а кубики добавляют азарта.'**
  String get stickersNardyText;

  /// No description provided for @stickersNardyOpen.
  ///
  /// In ru, this message translates to:
  /// **'Нарды в RuStore'**
  String get stickersNardyOpen;

  /// No description provided for @packFree.
  ///
  /// In ru, this message translates to:
  /// **'Бесплатно'**
  String get packFree;

  /// No description provided for @packFreeOpen.
  ///
  /// In ru, this message translates to:
  /// **'Открыть бесплатно'**
  String get packFreeOpen;

  /// No description provided for @packOpen.
  ///
  /// In ru, this message translates to:
  /// **'Открыть'**
  String get packOpen;

  /// No description provided for @settingsDragAssist.
  ///
  /// In ru, this message translates to:
  /// **'Фигура в руке'**
  String get settingsDragAssist;

  /// No description provided for @settingsDragAssistHint.
  ///
  /// In ru, this message translates to:
  /// **'Как видно клетку под пальцем при перетаскивании'**
  String get settingsDragAssistHint;

  /// No description provided for @settingsDragLoupe.
  ///
  /// In ru, this message translates to:
  /// **'Лупа'**
  String get settingsDragLoupe;

  /// No description provided for @settingsDragLift.
  ///
  /// In ru, this message translates to:
  /// **'Над пальцем'**
  String get settingsDragLift;

  /// No description provided for @settingsDragOff.
  ///
  /// In ru, this message translates to:
  /// **'Обычно'**
  String get settingsDragOff;

  /// No description provided for @stickersShumokOpenAppStore.
  ///
  /// In ru, this message translates to:
  /// **'Шумок в App Store'**
  String get stickersShumokOpenAppStore;

  /// No description provided for @gameUndoCount.
  ///
  /// In ru, this message translates to:
  /// **'Отменить · {count}'**
  String gameUndoCount(int count);

  /// No description provided for @gameUndoOutTitle.
  ///
  /// In ru, this message translates to:
  /// **'Бесплатные отмены закончились'**
  String get gameUndoOutTitle;

  /// No description provided for @gameUndoOutText.
  ///
  /// In ru, this message translates to:
  /// **'Посмотреть короткий ролик, чтобы взять ход назад?'**
  String get gameUndoOutText;

  /// No description provided for @settingsSourceCode.
  ///
  /// In ru, this message translates to:
  /// **'Исходный код'**
  String get settingsSourceCode;

  /// No description provided for @settingsSourceCodeHint.
  ///
  /// In ru, this message translates to:
  /// **'GNU GPL v3 · github.com/nightdevcraft/chess'**
  String get settingsSourceCodeHint;

  /// No description provided for @stickersNardyOpenAppStore.
  ///
  /// In ru, this message translates to:
  /// **'Нарды в App Store'**
  String get stickersNardyOpenAppStore;

  /// No description provided for @settingsDemoKeys.
  ///
  /// In ru, this message translates to:
  /// **'Демо-ключи'**
  String get settingsDemoKeys;

  /// No description provided for @settingsGroupOurApps.
  ///
  /// In ru, this message translates to:
  /// **'Наши приложения'**
  String get settingsGroupOurApps;

  /// No description provided for @ourAppsShumok.
  ///
  /// In ru, this message translates to:
  /// **'Шумок'**
  String get ourAppsShumok;

  /// No description provided for @ourAppsShumokAbout.
  ///
  /// In ru, this message translates to:
  /// **'Дождь, море и белый шум для сна'**
  String get ourAppsShumokAbout;

  /// No description provided for @ourAppsNardy.
  ///
  /// In ru, this message translates to:
  /// **'Нарды'**
  String get ourAppsNardy;

  /// No description provided for @ourAppsNardyAbout.
  ///
  /// In ru, this message translates to:
  /// **'Длинные и короткие, с компьютером и вдвоём'**
  String get ourAppsNardyAbout;

  /// No description provided for @ourAppsOpen.
  ///
  /// In ru, this message translates to:
  /// **'Открыть'**
  String get ourAppsOpen;

  /// No description provided for @updateAvailable.
  ///
  /// In ru, this message translates to:
  /// **'Доступна новая версия'**
  String get updateAvailable;

  /// No description provided for @updateAvailableVersion.
  ///
  /// In ru, this message translates to:
  /// **'Доступна версия {version}'**
  String updateAvailableVersion(String version);

  /// No description provided for @updateRequired.
  ///
  /// In ru, this message translates to:
  /// **'Эта версия устарела, обновите приложение'**
  String get updateRequired;

  /// No description provided for @updateAction.
  ///
  /// In ru, this message translates to:
  /// **'Обновить'**
  String get updateAction;

  /// No description provided for @updateDismiss.
  ///
  /// In ru, this message translates to:
  /// **'Скрыть'**
  String get updateDismiss;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ru'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ru':
      return AppLocalizationsRu();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
