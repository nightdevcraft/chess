import 'dart:math';

import 'package:chess/app/env.dart';
import 'package:chess/app/nav/duo_frame.dart';
import 'package:chess/app/theme.dart';
import 'package:chess/app/widgets.dart';
import 'package:chess/core/ads/ad_service.dart';
import 'package:chess/core/ads/ads_coordinator.dart';
import 'package:chess/core/analytics/analytics.dart';
import 'package:chess/core/config/app_config.dart';
import 'package:chess/core/remote_config/remote_config.dart';
import 'package:chess/features/board/board_theme.dart';
import 'package:chess/features/board/piece_art.dart';
import 'package:chess/features/progress/progress_provider.dart';
import 'package:chess/features/progress/styles_catalog.dart';
import 'package:chess/features/settings/game_settings.dart';
import 'package:chess/l10n/l10n.dart';
import 'package:chess_engine/chess_engine.dart' show Role, Side;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// На macOS рекламы нет (у Яндекса нет SDK для Mac) — наборы там бесплатно
/// (см. [Distribution.packsFree]).
bool _packsFree(WidgetRef ref) => ref.watch(appConfigProvider).distribution.packsFree;

/// Вкладка «Наборы»: карточки наборов и заглушка «Скоро новый набор».
class PackList extends StatelessWidget {
  const PackList({super.key});

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 760;
    return ListView(
      padding: wide ? EdgeInsets.fromLTRB(28, 16, 28, DuoLayout.scrollEnd(context, 24)) : EdgeInsets.fromLTRB(16, 14, 16, DuoLayout.scrollEnd(context, 24)),
      children: [
        for (final p in kPacks) ...[_PackCard(pack: p), const SizedBox(height: 14)],
        const _SoonCard(),
      ],
    );
  }
}

/// Тема доски набора — у неё фон, цвета и шрифт набора.
BoardTheme _packTheme(WidgetRef ref, StylePack p) => ref.watch(themesProvider)[p.board] ?? BoardTheme.night;

TextStyle _head(BoardTheme t, double size, Color color) => TextStyle(
  fontFamily: t.headFont ?? 'Onest',
  fontSize: t.headFont == 'MarckScript' ? size * 1.2 : size,
  height: 1,
  color: color,
);

class _PackCard extends ConsumerWidget {
  const _PackCard({required this.pack});

  final StylePack pack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = BoardThemeScope.of(context);
    final l = context.l10n;
    final pt = _packTheme(ref, pack);
    final owned = ref.watch(ownedItemsProvider).contains(pack.id);
    final settings = ref.watch(gameSettingsProvider);
    final intact = owned && settings.hasPackIntact(pack);
    final modified = owned && !intact && settings.packId == pack.id;
    final ads = ref.watch(progressProvider.select((p) => p.packAds[pack.id] ?? 0));
    final need = packAdsNeeded(ref.watch(remoteConfigProvider.select((c) => c.app)));
    final status = intact
        ? l.packChosen
        : modified
        ? '${pack.name.of(context)} · ${l.packModified}'
        : owned
        ? l.packOwned
        : _packsFree(ref)
        ? l.packFree
        : l.packWatch(min(ads, need), need);
    final army = collectionItem(pack.pieces)?.key ?? 'classic';
    return Semantics(
      button: true,
      selected: intact,
      child: GestureDetector(
        onTap: () => showPackSheet(context, pack),
        child: Container(
          height: 172,
          decoration: BoxDecoration(color: pt.background, borderRadius: BorderRadius.circular(18)),
          // Рамка выбранного набора — поверх фона: иначе картинка закрывает
          // её на скруглённых углах.
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: intact ? t.accentText : Colors.transparent, width: 2),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (pt.backdrop != null) Image.asset(pt.backdrop!, fit: BoxFit.cover),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [Color(0xD0000000), Color(0x60000000), Color(0x00000000)]),
                ),
              ),
              Positioned(
                right: 10,
                top: 16,
                child: Transform.rotate(angle: 0.07, child: ThemeSwatch(theme: pt, size: 104)),
              ),
              Positioned(
                right: 70,
                bottom: -6,
                width: 96,
                child: Image.asset(
                  PieceArt.asset(army, Side.white, Role.king),
                  errorBuilder: (_, _, _) => const SizedBox(),
                ),
              ),
              Positioned(
                left: 14,
                top: 14,
                bottom: 14,
                width: 170,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(pack.name.of(context), style: _head(pt, 30, pt.accentText)),
                    const SizedBox(height: 6),
                    Text(
                      pack.includes.first.of(context),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: body(12.5, color: const Color(0xFFEDE6DA)),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        color: owned ? Colors.black.withValues(alpha: 0.35) : pt.button,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Text(status, style: body(13, weight: 800, color: owned ? pt.accentText : pt.onButton)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SoonCard extends StatelessWidget {
  const _SoonCard();

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    return Container(
      height: 110,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: t.textMuted.withValues(alpha: 0.5), width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.hourglass_top_rounded, color: t.textMuted),
          const SizedBox(width: 10),
          Text(context.l10n.packSoon, style: body(15, weight: 700, color: t.textMuted)),
        ],
      ),
    );
  }
}

/// Диалог набора: что входит и кнопка — выбрать, вернуть, купить или ролик.
Future<void> showPackSheet(BuildContext context, StylePack pack) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _PackSheet(pack: pack),
);

class _PackSheet extends ConsumerStatefulWidget {
  const _PackSheet({required this.pack});

  final StylePack pack;

  @override
  ConsumerState<_PackSheet> createState() => _PackSheetState();
}

class _PackSheetState extends ConsumerState<_PackSheet> {
  bool _loading = false;

  Future<void> _watch() async {
    setState(() => _loading = true);
    final progress = ref.read(progressProvider.notifier);
    final RewardOutcome outcome;
    try {
      outcome = await ref.read(adsCoordinatorProvider).showRewarded('pack');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
    if (outcome == RewardOutcome.rewarded) {
      final n = (ref.read(progressProvider).packAds[widget.pack.id] ?? 0) + 1;
      final need = packAdsNeeded(ref.read(remoteConfigProvider).app);
      // Воронка: на каком ролике бросают (n из need).
      ref.read(analyticsProvider).send(AnalyticsEvent('pack_ad', {'pack': widget.pack.id, 'n': n, 'need': need}));
      progress.watchPackAd(widget.pack.id);
    }
    if (!mounted) return;
    if (outcome == RewardOutcome.failed) {
      showToast(context, context.l10n.collectionAdFailed, icon: Icons.wifi_off_rounded);
    }
  }

  void _apply() {
    ref.read(gameSettingsProvider.notifier).update((s) => s.withPack(widget.pack));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    final l = context.l10n;
    final pack = widget.pack;
    final pt = _packTheme(ref, pack);
    final owned = ref.watch(ownedItemsProvider).contains(pack.id);
    final settings = ref.watch(gameSettingsProvider);
    final intact = owned && settings.hasPackIntact(pack);
    final ads = ref.watch(progressProvider.select((p) => p.packAds[pack.id] ?? 0));
    final need = packAdsNeeded(ref.watch(remoteConfigProvider.select((c) => c.app)));
    final Widget action;
    if (owned) {
      action = FilledButton(
        onPressed: intact ? null : _apply,
        child: Text(intact ? l.packChosen : (settings.packId == pack.id ? l.packRestore : l.packApply)),
      );
    } else if (_packsFree(ref)) {
      action = FilledButton(
        onPressed: () => ref.read(progressProvider.notifier).unlockPack(pack.id),
        child: Text(l.packFreeOpen),
      );
    } else if (ads >= need) {
      // Роликов уже хватает: порог в удалённом конфиге снизили.
      action = FilledButton(
        onPressed: () => ref.read(progressProvider.notifier).claimPackByAds(pack.id),
        child: Text(l.packOpen),
      );
    } else {
      final watch = FilledButton.icon(
        onPressed: _loading ? null : _watch,
        icon: const Icon(Icons.play_circle_outline_rounded),
        label: Text(_loading ? l.adLoading : l.packWatch(ads, need)),
      );
      // Дев-сборка: открыть сразу — в симуляторе роликов нет.
      action = kDevTools
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                watch,
                TextButton(
                  onPressed: () => ref.read(progressProvider.notifier).unlockPack(pack.id),
                  child: const Text('Открыть сразу (дев)'),
                ),
              ],
            )
          : watch;
    }
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.packTitle, style: body(13, color: t.textMuted)),
            const SizedBox(height: 4),
            Text(pack.name.of(context), style: _head(pt, 36, t.accentText)),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: pt.texture == null ? ThemeSwatch(theme: pt) : Image.asset(pt.texture!, fit: BoxFit.cover),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: pt.backdrop == null ? const SizedBox() : Image.asset(pt.backdrop!, fit: BoxFit.cover),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _Cast(army: collectionItem(pack.pieces)?.key ?? 'classic', background: pt.background),
            const SizedBox(height: 14),
            Text(l.packIncludes, style: body(13, weight: 800, color: t.textMuted)),
            const SizedBox(height: 6),
            for (final line in pack.includes)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.check_rounded, size: 18, color: t.accentText),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(line.of(context), style: body(14.5, color: t.text)),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            action,
          ],
        ),
      ),
    );
  }
}

/// Персонажи армии набора в полный рост: светлые, затем тёмные. Лента
/// прокручивается вбок.
class _Cast extends StatelessWidget {
  const _Cast({required this.army, required this.background});

  final String army;
  final Color background;

  static const _roles = [Role.king, Role.queen, Role.rook, Role.bishop, Role.knight, Role.pawn];

  @override
  Widget build(BuildContext context) {
    final figures = [
      for (final side in [Side.white, Side.black])
        for (final role in _roles) PieceArt.asset(army, side, role),
    ];
    return Container(
      height: 112,
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(10)),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        itemCount: figures.length,
        separatorBuilder: (_, i) => SizedBox(width: i == 5 ? 14 : 2),
        itemBuilder: (_, i) => Image.asset(
          figures[i],
          width: 88,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => const SizedBox(width: 88),
        ),
      ),
    );
  }
}
