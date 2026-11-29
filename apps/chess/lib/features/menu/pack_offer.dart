import 'dart:async';
import 'dart:math';

import 'package:chess/app/theme.dart';
import 'package:chess/core/analytics/analytics.dart';
import 'package:chess/core/config/app_config.dart';
import 'package:chess/core/storage/kv_store.dart';
import 'package:chess/features/board/board_theme.dart';
import 'package:chess/features/progress/progress_provider.dart';
import 'package:chess/features/progress/styles_catalog.dart';
import 'package:chess/l10n/l10n.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final packOfferPolicyProvider = Provider<PackOfferPolicy>(
  (ref) => PackOfferPolicy(ref.read(kvStoreProvider)),
);

final class PackOfferPolicy {
  PackOfferPolicy(this._kv, {DateTime Function()? clock, bool Function()? draw})
    : _clock = clock ?? DateTime.now,
      _draw = draw ?? (() => Random().nextInt(4) == 0);

  final KvStore _kv;
  final DateTime Function() _clock;
  final bool Function() _draw;
  static const _lastShown = 'packOffer.lastShown';
  bool _entered = false;

  bool _reviewOnReturn = false;

  // Системное окно оценки не сообщает, когда игрок его закрыл.
  void deferOnReviewReturn() => _reviewOnReturn = true;

  bool takeReviewDeferral() {
    final deferred = _reviewOnReturn;
    _reviewOnReturn = false;
    return deferred;
  }

  bool shouldShow({required int completedGames, required bool hasLockedPacks}) {
    if (_entered) return false;
    if (completedGames < 2 || !hasLockedPacks) return false;
    final lastShown = _kv.get<int>(_lastShown);
    if (lastShown != null &&
        _clock().difference(DateTime.fromMillisecondsSinceEpoch(lastShown)) <
            const Duration(days: 7)) {
      return false;
    }
    _entered = true;
    return _draw();
  }

  Future<void> recordShown() =>
      _kv.put(_lastShown, _clock().millisecondsSinceEpoch);
}

Future<bool> maybeShowPackOffer(BuildContext context, WidgetRef ref) async {
  if (defaultTargetPlatform != TargetPlatform.android &&
      defaultTargetPlatform != TargetPlatform.iOS) {
    return false;
  }
  if (!ref.read(appConfigProvider).adsEnabled) return false;
  final owned = ref.read(ownedItemsProvider);
  final locked = kPacks.where((pack) => !owned.contains(pack.id)).toList();
  final policy = ref.read(packOfferPolicyProvider);
  if (!policy.shouldShow(
    completedGames: ref.read(progressProvider).played,
    hasLockedPacks: locked.isNotEmpty,
  )) {
    return false;
  }
  final analytics = ref.read(analyticsProvider);
  final packs = locked.map((pack) => pack.id).join(',');
  final result = showModalBottomSheet<_OfferChoice>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _PackOfferSheet(packs: locked),
  );
  unawaited(policy.recordShown());
  analytics.send(AnalyticsEvent('pack_offer_shown', {'packs': packs}));
  final choice = await result ?? _OfferChoice.dismissed;
  analytics.send(
    AnalyticsEvent('pack_offer_choice', {
      'packs': packs,
      'choice': choice.name,
    }),
  );
  return choice == _OfferChoice.browse;
}

enum _OfferChoice { browse, later, dismissed }

class _PackOfferSheet extends StatelessWidget {
  const _PackOfferSheet({required this.packs});

  final List<StylePack> packs;

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    final lang = context.lang;
    final names = packs
        .map((pack) => '«${pack.name.get(lang)}»')
        .join(const Tr(' и ', ' and ').get(lang));
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 2, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${const Tr('Попробуйте', 'Try').get(lang)} $names',
              style: display(23, color: t.text),
            ),
            const SizedBox(height: 6),
            Text(
              const Tr(
                'Наборы со своими досками, фигурами и эффектами.',
                'Packs with their own boards, pieces and effects.',
              ).get(lang),
              style: body(14, color: t.textMuted),
            ),
            const SizedBox(height: 18),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (index, pack) in packs.indexed) ...[
                  if (index > 0) const SizedBox(width: 12),
                  Expanded(child: _PackPreview(pack: pack)),
                ],
              ],
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => Navigator.pop(context, _OfferChoice.browse),
              child: Text(
                const Tr('Посмотреть наборы', 'Browse packs').get(lang),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, _OfferChoice.later),
              child: Text(const Tr('Позже', 'Later').get(lang)),
            ),
          ],
        ),
      ),
    );
  }
}

class _PackPreview extends ConsumerWidget {
  const _PackPreview({required this.pack});

  final StylePack pack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final backdrop = ref.watch(themesProvider)[pack.board]?.backdrop;
    final forest = pack.id == 'pack.forest';
    final description = forest
        ? const Tr('Эльфы против орков', 'Elves vs orcs')
        : const Tr('Римляне и варвары', 'Romans and barbarians');
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: ColoredBox(
        color: forest ? const Color(0xFF17332C) : const Color(0xFF3A2927),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (backdrop != null)
              Image.asset(backdrop, height: 108, fit: BoxFit.cover),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    pack.name.get(context.lang),
                    style: body(16, weight: 800, color: Colors.white),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    description.get(context.lang),
                    style: body(12, color: const Color(0xFFD6DDE9)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
