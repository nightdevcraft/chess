import 'package:chess/core/ads/ad_rules.dart';
import 'package:chess/core/ads/interstitial_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DateTime now;
  DateTime clock() => now;

  setUp(() => now = DateTime(2026, 9, 28, 12));

  InterstitialPolicy policy([InterstitialRules rules = const InterstitialRules()]) =>
      InterstitialPolicy(rules: rules, clock: clock);

  test('никогда во время партии', () {
    final p = policy(const InterstitialRules(
      firstAfterLaunch: Duration.zero,
      firstAfterGames: 0,
    ));
    expect(p.canShow(betweenGames: false), isFalse);
    expect(p.canShow(betweenGames: true), isTrue);
  });

  test('не раньше первой партии и задержки после запуска', () {
    final p = policy(const InterstitialRules(
      firstAfterGames: 1,
      firstAfterLaunch: Duration(minutes: 2),
    ));
    expect(p.canShow(betweenGames: true), isFalse);
    p.onGameFinished();
    expect(p.canShow(betweenGames: true), isFalse);
    now = now.add(const Duration(minutes: 2));
    expect(p.canShow(betweenGames: true), isTrue);
  });

  test('не чаще раза в 3.5 минуты', () {
    final p = policy(const InterstitialRules(
      firstAfterLaunch: Duration.zero,
      minInterval: Duration(seconds: 210),
      firstAfterGames: 1,
      everyGames: 1,
    ));
    p.onGameFinished();
    expect(p.canShow(betweenGames: true), isTrue);
    p.onInterstitialShown();
    now = now.add(const Duration(minutes: 3));
    p.onGameFinished();
    expect(p.canShow(betweenGames: true), isFalse);
    now = now.add(const Duration(seconds: 31));
    expect(p.canShow(betweenGames: true), isTrue);
  });

  test('после ролика с вознаграждением — пауза', () {
    final p = policy(const InterstitialRules(
      firstAfterLaunch: Duration.zero,
      firstAfterGames: 1,
      afterRewardedCooldown: Duration(minutes: 3),
    ));
    p.onGameFinished();
    p.onRewardedWatched();
    expect(p.canShow(betweenGames: true), isFalse);
    now = now.add(const Duration(minutes: 3));
    expect(p.canShow(betweenGames: true), isTrue);
  });

  test('потолок за сессию', () {
    final p = policy(const InterstitialRules(
      firstAfterLaunch: Duration.zero,
      minInterval: Duration.zero,
      maxPerSession: 2,
    ));
    p.onGameFinished();
    p.onInterstitialShown();
    p.onInterstitialShown();
    expect(p.canShow(betweenGames: true), isFalse);
  });

  test('выключено конфигом', () {
    final p = policy(const InterstitialRules(
      enabled: false,
      firstAfterLaunch: Duration.zero,
      firstAfterGames: 0,
    ));
    expect(p.canShow(betweenGames: true), isFalse);
  });

  test('реклама при открытии: не на первых запусках', () {
    const rules = AppOpenRules(skipFirstLaunches: 2);
    expect(
      shouldShowAppOpen(rules: rules, launchCount: 2, coldStart: true),
      isFalse,
    );
    expect(
      shouldShowAppOpen(rules: rules, launchCount: 3, coldStart: true),
      isTrue,
    );
    expect(
      shouldShowAppOpen(rules: rules, launchCount: 3, coldStart: false),
      isFalse,
    );
  });

  test('по умолчанию: не раньше второй партии и не чаще чем через партию', () {
    final p = policy();
    now = now.add(const Duration(minutes: 30));
    p.onGameFinished();
    expect(p.canShow(betweenGames: true), isFalse, reason: 'первая партия — без рекламы');
    p.onGameFinished();
    expect(p.canShow(betweenGames: true), isTrue);
    p.onInterstitialShown();
    now = now.add(const Duration(minutes: 20));
    p.onGameFinished();
    expect(p.canShow(betweenGames: true), isFalse, reason: 'через партию');
    p.onGameFinished();
    expect(p.canShow(betweenGames: true), isTrue);
  });
}
