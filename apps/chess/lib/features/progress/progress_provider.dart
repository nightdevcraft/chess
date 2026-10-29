import 'dart:async';
import 'dart:convert';

import 'package:chess/core/analytics/analytics.dart';
import 'package:chess/core/remote_config/remote_config.dart';
import 'package:chess/core/settings/core_settings.dart';
import 'package:chess/core/storage/kv_store.dart';
import 'package:chess/features/events/seasonal_events.dart';
import 'package:chess/features/game/match_controller.dart';
import 'package:chess/features/progress/progress.dart';
import 'package:chess/features/progress/styles_catalog.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Идущий сезонный ивент. Пересчитывается при новом удалённом конфиге;
/// экраны, которым важна смена дня, перечитывают его сами
/// ([ProgressNotifier] берёт сезон на момент партии).
final activeSeasonProvider = Provider<Season?>((ref) {
  final app = ref.watch(remoteConfigProvider.select((c) => c.app));
  return _season(ref.watch(devSeasonProvider), app);
});

/// Дев-переключатель ивента: `null` — по календарю, `''` — ни одного, иначе
/// id ивента, который идёт с сегодняшнего дня неделю. Только в памяти:
/// после перезапуска снова календарь.
final devSeasonProvider = NotifierProvider<DevSeason, String?>(DevSeason.new);

class DevSeason extends Notifier<String?> {
  @override
  String? build() => null;

  void set(String? id) => state = id;
}

Season? _season(String? dev, Map<String, Object?> app) {
  final now = eventClock();
  if (dev == null) return activeSeason(now, app);
  final e = eventById(dev);
  if (e == null) return null;
  // Ключ сезона — текущий год, как у настоящего: задания засчитываются в него.
  return Season(e, DateTime(now.year, now.month, now.day), DateTime(now.year, now.month, now.day + 7));
}

final progressProvider = NotifierProvider<ProgressNotifier, Progress>(ProgressNotifier.new);

/// Открытые предметы коллекции. С секретом «для своих» открыто всё.
final ownedItemsProvider = Provider<Set<String>>((ref) {
  if (ref.watch(coreSettingsProvider.select((s) => s.unlockAll))) {
    return {for (final i in kCollection) i.id};
  }
  // Только список открытого: подсказка или сыгранная партия не должны
  // пересобирать тему и всё, что от неё зависит.
  final styles = ref.watch(progressProvider.select((p) => p.styles));
  return {
    for (final i in kCollection)
      if (i.isFree || styles.contains(i.id)) i.id,
  };
});

/// Что открылось последним — экран показывает тосты и сбрасывает.
final progressNewsProvider = NotifierProvider<ProgressNews, List<ProgressDelta>>(ProgressNews.new);

class ProgressNews extends Notifier<List<ProgressDelta>> {
  @override
  List<ProgressDelta> build() => const [];

  void push(ProgressDelta d) {
    if (!d.isEmpty) state = [...state, d];
  }

  ProgressDelta? pop() {
    if (state.isEmpty) return null;
    final first = state.first;
    state = state.sublist(1);
    return first;
  }
}

class ProgressNotifier extends Notifier<Progress> {
  static const _key = 'progress';

  @override
  Progress build() {
    final raw = ref.watch(kvStoreProvider).get<String>(_key);
    if (raw == null) return const Progress();
    try {
      // Условия новых предметов коллекции могли быть выполнены ещё до
      // обновления — открываем их сразу, без тостов.
      return Progress.fromJson((jsonDecode(raw) as Map).cast<String, Object?>()).syncUnlocks();
    } catch (error, stack) {
      // Не читается — сохраняем копию: следующая запись иначе затрёт
      // прогресс навсегда, а так его можно будет достать и починить.
      final kv = ref.read(kvStoreProvider);
      unawaited(kv.put('$_key.corrupt.${DateTime.now().millisecondsSinceEpoch}', raw).catchError((Object _) {}));
      FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stack, library: 'chess/progress'));
      return const Progress();
    }
  }

  void _commit((Progress, ProgressDelta) r, [AnalyticsEvent? event, String by = 'match']) {
    state = r.$1;
    ref.read(kvStoreProvider).put(_key, jsonEncode(state.toJson()));
    ref.read(progressNewsProvider.notifier).push(r.$2);
    // Всё, что открывается и выдаётся, — в метрику: так видно, до чего
    // игроки доходят и что их держит.
    final a = ref.read(analyticsProvider);
    if (event != null) a.send(event);
    for (final id in r.$2.achievements) {
      a.send(AnalyticsEvent('achievement', {'id': id}));
    }
    for (final id in r.$2.styles) {
      a.send(AnalyticsEvent('style_unlock', {'id': id, 'by': by}));
    }
    for (final id in r.$2.quests) {
      a.send(AnalyticsEvent('event_quest', {'id': id}));
    }
  }

  void recordMatch(MatchSummary s, {bool inTournament = false}) {
    // Сезон — на момент окончания партии, а не тот, что был при запуске.
    final season = _season(ref.read(devSeasonProvider), ref.read(remoteConfigProvider).app);
    final r = state.applyMatch(s, inTournament: inTournament, season: season);
    _commit(r, AnalyticsEvent('rating', {'value': r.$1.rating.round(), 'played': r.$1.played}));
  }

  /// Предмет коллекции за ролик с вознаграждением.
  void unlockStyle(String id) => _commit(state.unlockStyle(id), null, 'ad');

  /// Ролик к набору (iOS); на последнем набор открывается.
  void watchPackAd(String id) =>
      _commit(state.watchPackAd(id, need: packAdsNeeded(ref.read(remoteConfigProvider).app)), null, 'pack_ad');

  /// Роликов уже хватает (порог снизили в конфиге) — открыть набор.
  void claimPackByAds(String id) {
    final need = packAdsNeeded(ref.read(remoteConfigProvider).app);
    if ((state.packAds[id] ?? 0) >= need) _commit(state.unlockStyle(id), null, 'pack_ad');
  }

  /// Набор открыт сразу (macOS, дев-сборка).
  void unlockPack(String id) => _commit(state.unlockStyle(id), null, 'purchase');

  void claimDaily() {
    final day = state.daily(DateTime.now()).day;
    _commit(state.claimDaily(DateTime.now()), AnalyticsEvent('daily_reward', {'day': day}), 'daily');
  }

  void claimTournament() => _commit(state.claimTournament(), const AnalyticsEvent('tournament_prize'), 'tournament');

  void solvePuzzle(String id) => _commit(
    state.solvePuzzle(id),
    AnalyticsEvent('puzzle_solved', {'id': id, 'total': state.puzzlesSolved.length + 1}),
  );

  void completeTutorial() => _commit(state.completeTutorial(), const AnalyticsEvent('tutorial_done'));

  void useHint() => _commit(state.useHint(), null, 'event');

  void refundHint() => _commit(state.addHint(), null, 'ad');

  /// Событие для стикеров: партия вдвоём, история бросков…
  void markEvent(String id) {
    if (state.events.contains(id)) return;
    _commit(state.markEvent(id), null, 'event');
  }
}
