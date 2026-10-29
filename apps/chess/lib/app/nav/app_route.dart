import 'package:chess/features/game/game_screen.dart';
import 'package:flutter/foundation.dart';

/// Ветки навигации. Порядок совпадает с `branches` в `app_shell.dart` и с
/// пунктами боковой панели.
abstract final class AppBranch {
  static const int play = 0;
  static const int tutorial = 1;
  static const int puzzles = 2;
  static const int tournament = 3;
  static const int styles = 4;
  static const int stats = 5;
  static const int rules = 6;
  static const int settings = 7;
}

/// Экраны приложения. Маршруты-корни веток сравниваются по типу: у каждой
/// ветки ровно один такой экран.
@immutable
sealed class AppRoute {
  const AppRoute();

  /// Корень ветки: у него нет «назад» внутри ветки.
  bool get isBranchRoot => false;

  @override
  bool operator ==(Object other) => other.runtimeType == runtimeType;

  @override
  int get hashCode => runtimeType.hashCode;
}

final class HomeRoute extends AppRoute {
  const HomeRoute();

  @override
  bool get isBranchRoot => true;
}

final class TutorialRoute extends AppRoute {
  const TutorialRoute();

  @override
  bool get isBranchRoot => true;
}

final class LessonRoute extends AppRoute {
  const LessonRoute(this.index);

  final int index;

  @override
  bool operator ==(Object other) => other is LessonRoute && other.index == index;

  @override
  int get hashCode => Object.hash(LessonRoute, index);
}

final class PuzzlesRoute extends AppRoute {
  const PuzzlesRoute();

  @override
  bool get isBranchRoot => true;
}

final class PuzzleRoute extends AppRoute {
  const PuzzleRoute(this.index);

  final int index;

  @override
  bool operator ==(Object other) => other is PuzzleRoute && other.index == index;

  @override
  int get hashCode => Object.hash(PuzzleRoute, index);
}

final class TournamentRoute extends AppRoute {
  const TournamentRoute();

  @override
  bool get isBranchRoot => true;
}

final class StylesRoute extends AppRoute {
  const StylesRoute();

  @override
  bool get isBranchRoot => true;
}

final class StatsRoute extends AppRoute {
  const StatsRoute();

  @override
  bool get isBranchRoot => true;
}

final class RulesRoute extends AppRoute {
  const RulesRoute();

  @override
  bool get isBranchRoot => true;
}

final class SettingsRoute extends AppRoute {
  const SettingsRoute();

  @override
  bool get isBranchRoot => true;
}

/// Партия — на весь экран, без боковой панели.
final class GameRoute extends AppRoute {
  const GameRoute(this.start);

  final MatchStart start;

  // Две партии — два разных экрана, даже с одинаковым стартом.
  @override
  bool operator ==(Object other) => identical(this, other);

  @override
  int get hashCode => identityHashCode(this);
}
