import 'package:chess/core/config/app_config.dart';
import 'package:chess/core/platform/external_links.dart';
import 'package:chess/core/rate/rate_prompt_policy.dart';
import 'package:chess/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Окно «Нравится игра?»: после победы, когда [RatePromptPolicy] разрешает.
/// «Оценить» открывает страницу игры в магазине (RuStore или App Store).
///
/// [record] = false — дев-показ: ответ не запоминается, и настоящая просьба
/// об оценке потом придёт как обычно.
Future<void> askRate(BuildContext context, WidgetRef ref, {bool record = true}) async {
  final answer = await showDialog<RateAnswer>(
    useRootNavigator: false,
    context: context,
    builder: (context) => AlertDialog(
      title: Text(context.l10n.gameRateTitle),
      content: Text(context.l10n.gameRateText(ref.read(appConfigProvider).storeName)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, RateAnswer.never), child: Text(context.l10n.gameRateNever)),
        TextButton(onPressed: () => Navigator.pop(context, RateAnswer.later), child: Text(context.l10n.gameRateLater)),
        FilledButton(onPressed: () => Navigator.pop(context, RateAnswer.rated), child: Text(context.l10n.gameRateRate)),
      ],
    ),
  );
  if (record) await ref.read(ratePromptPolicyProvider).answer(answer ?? RateAnswer.later);
  if (answer == RateAnswer.rated) await ref.read(externalLinksProvider).openStorePage();
}
