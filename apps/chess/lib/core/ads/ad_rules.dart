import 'dart:math';

/// Правила частоты рекламы. Приезжают удалённым конфигом, поэтому разбор
/// терпим к мусору: любое непонятное поле — значение по умолчанию.
final class InterstitialRules {
  const InterstitialRules({
    this.enabled = true,
    this.minInterval = const Duration(minutes: 8),
    this.firstAfterLaunch = const Duration(minutes: 5),
    this.firstAfterGames = 2,
    this.everyGames = 2,
    this.afterRewardedCooldown = const Duration(minutes: 5),
    this.maxPerSession = 4,
  });

  final bool enabled;

  /// Не чаще раза в столько.
  final Duration minInterval;

  /// Между двумя показами — не меньше стольких сыгранных партий.
  final int everyGames;

  /// Не раньше, чем через столько после запуска.
  final Duration firstAfterLaunch;

  /// Первая межстраничная — не раньше, чем после стольких сыгранных партий
  /// за сессию.
  final int firstAfterGames;

  /// После досмотренного ролика с вознаграждением межстраничная ждёт дольше:
  /// человек только что посмотрел рекламу сам.
  final Duration afterRewardedCooldown;

  /// Потолок за сессию; 0 — без потолка.
  final int maxPerSession;

  /// Нижние границы для значений из удалённого конфига: одна опечатка в
  /// JSON (`0` вместо `480`) не должна включить рекламу после каждой партии.
  /// Реже показывать — пожалуйста, чаще этих границ — нельзя.
  static const minIntervalFloor = Duration(minutes: 3);
  static const firstAfterLaunchFloor = Duration(minutes: 2);
  static const afterRewardedFloor = Duration(minutes: 2);
  static const maxPerSessionCeil = 6;

  factory InterstitialRules.fromJson(Object? json) {
    const d = InterstitialRules();
    if (json is! Map) return d;
    Duration atLeast(Duration? v, Duration floor, Duration def) {
      final x = v ?? def;
      return x < floor ? floor : x;
    }

    final perSession = _int(json['maxPerSession']) ?? d.maxPerSession;
    return InterstitialRules(
      enabled: _bool(json['enabled']) ?? d.enabled,
      minInterval: atLeast(_seconds(json['minIntervalSec']), minIntervalFloor, d.minInterval),
      firstAfterLaunch: atLeast(_seconds(json['firstAfterLaunchSec']), firstAfterLaunchFloor, d.firstAfterLaunch),
      firstAfterGames: max(1, _int(json['firstAfterGames']) ?? d.firstAfterGames),
      everyGames: max(1, _int(json['everyGames']) ?? d.everyGames),
      afterRewardedCooldown: atLeast(_seconds(json['afterRewardedSec']), afterRewardedFloor, d.afterRewardedCooldown),
      // 0 («без потолка») и слишком большие значения — к безопасному потолку.
      maxPerSession: perSession == 0 || perSession > maxPerSessionCeil ? maxPerSessionCeil : perSession,
    );
  }
}

final class AppOpenRules {
  const AppOpenRules({this.enabled = true, this.skipFirstLaunches = 2});

  final bool enabled;

  /// Первые запуски без рекламы: человек ещё знакомится с игрой.
  final int skipFirstLaunches;

  factory AppOpenRules.fromJson(Object? json) {
    const d = AppOpenRules();
    if (json is! Map) return d;
    return AppOpenRules(
      enabled: _bool(json['enabled']) ?? d.enabled,
      skipFirstLaunches: _int(json['skipFirstLaunches']) ?? d.skipFirstLaunches,
    );
  }
}

bool? _bool(Object? v) => v is bool ? v : null;

int? _int(Object? v) => v is int && v >= 0 ? v : null;

Duration? _seconds(Object? v) => v is num && v >= 0 ? Duration(milliseconds: (v * 1000).round()) : null;
