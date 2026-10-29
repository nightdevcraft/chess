import 'package:chess/core/rate/rate_prompt_policy.dart';
import 'package:chess/core/storage/kv_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DateTime now;
  late MemoryKvStore kv;
  late RatePromptPolicy policy;

  setUp(() async {
    now = DateTime(2026, 9, 1);
    kv = MemoryKvStore();
    policy = RatePromptPolicy(kv, clock: () => now);
    await policy.onLaunch();
  });

  Future<void> wins(int n) async {
    for (var i = 0; i < n; i++) {
      await policy.onWin();
    }
  }

  test('нужно три победы и два дня с установки', () async {
    await wins(3);
    expect(policy.shouldAsk(), isFalse);
    now = now.add(const Duration(days: 2));
    expect(policy.shouldAsk(), isTrue);
  });

  test('«Позже» — снова через месяц', () async {
    await wins(3);
    now = now.add(const Duration(days: 3));
    await policy.answer(RateAnswer.later);
    expect(policy.shouldAsk(), isFalse);
    now = now.add(const Duration(days: 31));
    expect(policy.shouldAsk(), isTrue);
  });

  test('«Оценил» — больше никогда', () async {
    await wins(3);
    now = now.add(const Duration(days: 3));
    await policy.answer(RateAnswer.rated);
    now = now.add(const Duration(days: 365));
    expect(policy.shouldAsk(), isFalse);
  });
}
