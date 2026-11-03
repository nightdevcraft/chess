import 'package:chess/core/rate/rate_prompt_policy.dart';
import 'package:chess/core/rate/store_review.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Форма оценки после победы, когда [RatePromptPolicy] разрешает: сразу, без
/// окна «Нравится игра?» перед ней (см. [StoreReview]).
///
/// [record] = false — дев-показ: показ не запоминается, и настоящая просьба
/// об оценке потом придёт как обычно.
Future<void> askRate(WidgetRef ref, {bool record = true}) async {
  if (record) await ref.read(ratePromptPolicyProvider).onShown();
  await ref.read(storeReviewProvider).rate();
}
