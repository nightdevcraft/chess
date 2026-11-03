import 'package:chess/core/storage/kv_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum RateAnswer { rated, later, never }

/// Когда просить оценку: после удачного момента (победа), не раньше чем через
/// пару дней после установки, и не надоедать: после показа формы — снова не
/// раньше чем через месяц.
///
/// Ответы «Оценил» и «Не спрашивать» остались от прежнего окна «Нравится
/// игра?»: кто так ответил, тех больше не просим.
final class RatePromptPolicy {
  RatePromptPolicy(this._kv, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final KvStore _kv;
  final DateTime Function() _clock;

  static const minWins = 3;
  static const minDaysInstalled = 2;
  static const laterDelay = Duration(days: 30);

  static const _kFirstSeen = 'core.rate.firstSeen';
  static const _kWins = 'core.rate.wins';
  static const _kAnswer = 'core.rate.answer';
  static const _kAskedAt = 'core.rate.askedAt';

  /// Вызывается при каждом запуске: запоминает момент первой установки.
  Future<void> onLaunch() async {
    if (!_kv.contains(_kFirstSeen)) {
      await _kv.put(_kFirstSeen, _clock().millisecondsSinceEpoch);
    }
  }

  Future<void> onWin() => _kv.put(_kWins, (_kv.get<int>(_kWins) ?? 0) + 1);

  bool shouldAsk() {
    final answer = _kv.get<String>(_kAnswer);
    if (answer == RateAnswer.rated.name || answer == RateAnswer.never.name) {
      return false;
    }
    if ((_kv.get<int>(_kWins) ?? 0) < minWins) return false;
    final now = _clock();
    final first = _kv.get<int>(_kFirstSeen);
    if (first == null) return false;
    final installed = DateTime.fromMillisecondsSinceEpoch(first);
    if (now.difference(installed) < const Duration(days: minDaysInstalled)) {
      return false;
    }
    final asked = _kv.get<int>(_kAskedAt);
    if (asked != null && now.difference(DateTime.fromMillisecondsSinceEpoch(asked)) < laterDelay) {
      return false;
    }
    return true;
  }

  /// Форма оценки показана: что в ней ответили, магазин не сообщает, так что
  /// следующая — не раньше чем через [laterDelay].
  Future<void> onShown() => _kv.put(_kAskedAt, _clock().millisecondsSinceEpoch);

  Future<void> answer(RateAnswer a) async {
    await _kv.put(_kAnswer, a.name);
    await _kv.put(_kAskedAt, _clock().millisecondsSinceEpoch);
  }
}

final ratePromptPolicyProvider = Provider<RatePromptPolicy>((ref) => RatePromptPolicy(ref.watch(kvStoreProvider)));
