import 'dart:math';

import 'package:chess/app/nav/app_nav.dart';
import 'package:chess/app/nav/duo_frame.dart';
import 'package:chess/app/theme.dart';
import 'package:chess/app/widgets.dart';
import 'package:chess/core/ads/ad_service.dart';
import 'package:chess/core/ads/ads_coordinator.dart';
import 'package:chess/core/analytics/analytics.dart';
import 'package:chess/core/config/app_config.dart';
import 'package:chess/core/platform/external_links.dart';
import 'package:chess/core/platform/store_links.dart';
import 'package:chess/core/settings/core_settings.dart';
import 'package:chess/features/board/board_effects.dart';
import 'package:chess/features/board/board_texture.dart';
import 'package:chess/features/board/board_theme.dart';
import 'package:chess/features/board/fx_sprites.dart';
import 'package:chess/features/board/piece_art.dart';
import 'package:chess/features/board/piece_shapes.dart';
import 'package:chess/features/progress/pack_list.dart';
import 'package:chess/features/progress/progress_provider.dart';
import 'package:chess/features/progress/sticker_card.dart';
import 'package:chess/features/progress/sticker_image.dart';
import 'package:chess/features/progress/styles_catalog.dart';
import 'package:chess/features/promo/cross_promo.dart';
import 'package:chess/features/settings/game_settings.dart';
import 'package:chess/features/settings/our_apps.dart';
import 'package:chess/l10n/l10n.dart';
import 'package:chess_engine/chess_engine.dart' show Role, Side;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

/// Each explicit request returns the collection to its first tab, including
/// when the shell has kept the collection screen mounted in another branch.
final packTabRequestProvider = NotifierProvider<PackTabRequest, int>(PackTabRequest.new);

class PackTabRequest extends Notifier<int> {
  @override
  int build() => 0;

  void openPacks() => state++;
}

/// Коллекция: доски, кубики, след хода и эффект победы. Закрытые предметы
/// показывают условие и прогресс к нему — видно, что осталось сделать.
class StylesScreen extends ConsumerWidget {
  const StylesScreen({super.key});

  static const _tabs = [
    CollectionKind.pack,
    CollectionKind.board,
    CollectionKind.pieces,
    CollectionKind.trail,
    CollectionKind.win,
    CollectionKind.sticker,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = BoardThemeScope.of(context);
    final l = context.l10n;
    final owned = ref.watch(ownedItemsProvider);
    final wide = MediaQuery.sizeOf(context).width >= 760;
    // Превью армий начинают грузиться сразу — к переходу на «Фигуры» готовы.
    for (final id in kArmyIds) {
      ref.watch(armyPreviewProvider(id));
    }
    String tab(CollectionKind k) => switch (k) {
      CollectionKind.pack => l.collectionTabPacks,
      CollectionKind.board => l.collectionTabBoards,
      CollectionKind.pieces => l.collectionTabPieces,
      CollectionKind.trail => l.collectionTabTrails,
      CollectionKind.win => l.collectionTabWin,
      CollectionKind.sticker => l.collectionTabStickers,
    };
    return DefaultTabController(
      key: ValueKey(ref.watch(packTabRequestProvider)),
      length: _tabs.length,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l.collectionTitle),
          leading: shellLeading(context),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(80),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(wide ? 28 : 16, 0, wide ? 28 : 16, 10),
                  child: _Summary(
                    owned: owned.length,
                    total: kCollection.where((i) => i.unlock != UnlockKind.pack || owned.contains(i.id)).length,
                  ),
                ),
                TabBar(
                  isScrollable: !wide,
                  tabAlignment: wide ? TabAlignment.fill : TabAlignment.start,
                  labelColor: t.text,
                  unselectedLabelColor: t.textMuted,
                  indicatorColor: t.accentText,
                  dividerColor: Colors.transparent,
                  labelStyle: body(15, weight: 800),
                  unselectedLabelStyle: body(15, weight: 600),
                  tabs: [
                    for (final k in _tabs)
                      Tab(
                        text:
                            '${tab(k)}  '
                            '${visibleItems(k, owned).where((i) => owned.contains(i.id)).length}/${visibleItems(k, owned).length}',
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        body: TabBarView(
          children: [
            for (final k in _tabs)
              switch (k) {
                CollectionKind.sticker => const _StickerGrid(),
                CollectionKind.pack => const PackList(),
                _ => _Grid(kind: k),
              },
          ],
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.owned, required this.total});

  final int owned;
  final int total;

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    return Row(
      children: [
        Text(context.l10n.collectionOwned(owned, total), style: body(14, weight: 700, color: t.textMuted)),
        const SizedBox(width: 12),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : owned / total,
              minHeight: 6,
              color: t.accentText,
              backgroundColor: t.surface,
            ),
          ),
        ),
      ],
    );
  }
}

class _Grid extends ConsumerWidget {
  const _Grid({required this.kind});

  final CollectionKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = visibleItems(kind, ref.watch(ownedItemsProvider));
    final wide = MediaQuery.sizeOf(context).width >= 760;
    return GridView.builder(
      padding: wide ? EdgeInsets.fromLTRB(28, 16, 28, DuoLayout.scrollEnd(context, 24)) : EdgeInsets.fromLTRB(16, 14, 16, DuoLayout.scrollEnd(context, 24)),
      // Телефон — две колонки, планшет и десктоп — сколько поместится.
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 240,
        mainAxisSpacing: 14,
        crossAxisSpacing: 14,
        childAspectRatio: 0.66,
      ),
      itemCount: items.length,
      itemBuilder: (context, i) => _ItemCard(item: items[i]),
    );
  }
}

class _ItemCard extends ConsumerWidget {
  const _ItemCard({required this.item});

  final CollectionItem item;

  String _selectedId(GameSettings s) => switch (item.kind) {
    CollectionKind.pack => s.packId,
    CollectionKind.board => s.themeId,
    CollectionKind.pieces => s.piecesId,
    CollectionKind.trail => s.trailId,
    CollectionKind.win => s.winId,
    CollectionKind.sticker => '',
  };

  void _select(WidgetRef ref) => ref
      .read(gameSettingsProvider.notifier)
      .update(
        (s) => switch (item.kind) {
          CollectionKind.pack => s,
          CollectionKind.board => s.copyWith(themeId: item.id),
          CollectionKind.pieces => s.copyWith(piecesId: item.id),
          CollectionKind.trail => s.copyWith(trailId: item.id),
          CollectionKind.win => s.copyWith(winId: item.id),
          CollectionKind.sticker => s,
        },
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = BoardThemeScope.of(context);
    final l = context.l10n;
    final themes = ref.watch(themesProvider);
    final settings = ref.watch(gameSettingsProvider);
    final isOwned = ref.watch(ownedItemsProvider).contains(item.id);
    final isSelected = isOwned && _selectedId(settings) == item.id;
    final adsOn = ref.watch(adsCoordinatorProvider).service.isAvailable;
    // Сезонный предмет роликом открывается только в дни своего ивента.
    final season = item.isSeasonal ? ref.watch(activeSeasonProvider) : null;
    final canWatch = item.unlock != UnlockKind.pack && (!item.isSeasonal || season?.event.id == item.param);
    // Только своя полоска: карточек десятки, и пересобирать все на любое
    // изменение прогресса незачем.
    final toward = isOwned ? null : ref.watch(progressProvider.select((p) => p.progressToward(item)));
    // Превью кубиков, следа и победы — на выбранной доске, без надетых
    // поверх предметов: так видно, как будет выглядеть именно этот.
    // Со спрайтами эффектов и текстурой доски — превью как в партии.
    final plain = themes[settings.themeId] ?? themes['night'] ?? BoardTheme.night;
    final tex = plain.texture;
    final board = (tex == null ? plain : plain.withTexture(ref.watch(boardTextureProvider(tex)).value)).withCosmetics(
      fx: ref.watch(fxSpritesProvider).value,
    );
    final name = collectionItemName(item.id, themes, context.lang);

    final Widget preview = switch (item.kind) {
      CollectionKind.board => FittedBox(child: ThemeSwatch(theme: themes[item.id] ?? BoardTheme.night, size: 120)),
      // Выбранный предмет показывает себя в деле: кубики бросаются, фишка
      // летит со следом, праздник идёт по кругу. Остальные — стоп-кадр.
      CollectionKind.pieces => _ArmyPreview(board: board, army: item.key),
      CollectionKind.trail => _LivePreview(
        active: isSelected,
        period: const Duration(milliseconds: 1700),
        painter: (t) => _TrailPreview(board, item.key, t),
      ),
      CollectionKind.win => _LivePreview(
        active: isSelected,
        period: BoardEffects.winDuration(item.key) + const Duration(milliseconds: 700),
        painter: (t) => _WinPreview(board, item.key, t),
      ),
      CollectionKind.sticker => StickerImage(item),
      CollectionKind.pack => const SizedBox.shrink(),
    };

    return Semantics(
      selected: isSelected,
      button: isOwned,
      child: Panel(
        color: isSelected ? t.accentText.withValues(alpha: 0.16) : null,
        onTap: isOwned
            ? () => _select(ref)
            : () => showToast(context, unlockText(l, item, context.lang, season: season), icon: Icons.lock_rounded),
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Opacity(
                      opacity: isOwned ? 1 : 0.5,
                      child: ClipRRect(borderRadius: BorderRadius.circular(12), child: preview),
                    ),
                  ),
                  if (!isOwned) Positioned(right: 6, top: 6, child: Icon(Icons.lock_rounded, color: t.text, size: 20)),
                  if (isSelected)
                    Positioned(
                      right: 6,
                      top: 6,
                      child: Icon(Icons.check_circle_rounded, color: t.accentText, size: 22),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(
              name,
              style: body(15, weight: 800, color: t.text).copyWith(height: 1.15),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              isSelected
                  ? l.collectionSelected
                  : (isOwned ? l.collectionUnlocked : unlockText(l, item, context.lang, season: season)),
              style: body(12.5, color: isSelected ? t.accentText : t.textMuted),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (toward != null) ...[const SizedBox(height: 6), _Toward(done: toward.$1, need: toward.$2)],
            if (!isOwned && adsOn && canWatch) ...[const SizedBox(height: 8), _AdUnlockButton(item: item)],
          ],
        ),
      ),
    );
  }
}

/// Прогресс к условию: полоска и «3 / 8».
class _Toward extends StatelessWidget {
  const _Toward({required this.done, required this.need});

  final int done;
  final int need;

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    final v = need <= 0 ? 1.0 : (done / need).clamp(0.0, 1.0);
    return Row(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(value: v, minHeight: 4, color: t.accentText, backgroundColor: t.background),
          ),
        ),
        const SizedBox(width: 8),
        Text('${min(done, need)} / $need', style: body(11.5, weight: 700, color: t.textMuted)),
      ],
    );
  }
}

/// Фон превью — кусочек поля выбранной доски.
void _field(Canvas canvas, Size size, BoardTheme b) {
  // Клетки выбранной доски (у текстурных — сама текстура): эффект видно
  // на той доске, где он будет в партии.
  final r = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12));
  canvas
    ..save()
    ..clipRRect(r);
  final cell = size.height / 3;
  final cols = (size.width / cell).ceil();
  final tex = b.textureImage;
  if (tex != null) {
    canvas.drawImageRect(
      tex,
      Rect.fromLTWH(0, 0, tex.width * min(cols, 8) / 8, tex.height * 3 / 8),
      Rect.fromLTWH(0, 0, cell * min(cols, 8), cell * 3),
      Paint()..filterQuality = FilterQuality.medium,
    );
  }
  if (tex == null || cols > 8) {
    for (var x = tex == null ? 0 : 8; x < cols; x++) {
      for (var y = 0; y < 3; y++) {
        canvas.drawRect(
          Rect.fromLTWH(x * cell, y * cell, cell + 0.5, cell + 0.5),
          Paint()..color = (x + y).isEven ? b.squareLight : b.squareDark,
        );
      }
    }
  }
  canvas.restore();
}

/// Превью, которое оживает, когда предмет выбран. `t` — 0..1 по кругу;
/// `null` — стоп-кадр (не выбран или «Уменьшить движение»).
class _LivePreview extends ConsumerStatefulWidget {
  const _LivePreview({required this.active, required this.period, required this.painter});

  final bool active;
  final Duration period;
  final CustomPainter Function(double? t) painter;

  @override
  ConsumerState<_LivePreview> createState() => _LivePreviewState();
}

class _LivePreviewState extends ConsumerState<_LivePreview> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: widget.period);

  bool get _animate =>
      widget.active &&
      !ref.read(coreSettingsProvider).reduceMotion &&
      !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);

  void _sync() {
    if (_animate) {
      if (!_a.isAnimating) _a.repeat();
    } else {
      _a.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_LivePreview old) {
    super.didUpdateWidget(old);
    _a.duration = widget.period;
    _sync();
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _a,
    builder: (context, _) => CustomPaint(painter: widget.painter(_a.isAnimating ? _a.value : null)),
  );
}

class _TrailPreview extends CustomPainter {
  _TrailPreview(this.board, this.kind, [this.t]);

  final BoardTheme board;
  final String kind;
  final double? t;

  @override
  void paint(Canvas canvas, Size size) {
    _field(canvas, size, board);
    final r = min(size.width, size.height) * 0.1;
    // Длинная дуга через всё превью.
    final a = Offset(size.width * 0.02, size.height * 0.95);
    final b = Offset(size.width * 0.98, size.height * 0.9);
    final mid = Offset(size.width * 0.45, -size.height * 0.35);
    Offset at(double x) => a * (1 - x) * (1 - x) + mid * 2 * x * (1 - x) + b * x * x;
    // Живое превью: фишка летит 60% круга, потом след гаснет у цели.
    final p = t == null ? 0.66 : Curves.easeInOutCubic.transform((t! / 0.6).clamp(0.0, 1.0)) * 0.9;
    final colors = PieceColors.of(board, Side.white);
    Rect box(Offset c) => Rect.fromCenter(center: c, width: r * 2.6, height: r * 2.6);
    if (t == null || t! < 0.75) {
      BoardEffects.paintTrail(
        canvas,
        at,
        p,
        kind,
        board,
        r,
        piece: (c) => paintPiece(canvas, box(c), Role.knight, Side.white, colors),
      );
    }
    if (BoardEffects.teleports(kind)) {
      // «Магия»: конь тает в начале пути и проявляется в конце.
      final q = p / 0.9;
      paintPiece(
        canvas,
        box(at(0)),
        Role.knight,
        Side.white,
        colors,
        opacity: BoardEffects.teleportOpacity(q, atStart: true, kind: kind),
      );
      paintPiece(
        canvas,
        box(at(1)),
        Role.knight,
        Side.white,
        colors,
        opacity: BoardEffects.teleportOpacity(q, atStart: false, kind: kind),
      );
      return;
    }
    paintPiece(canvas, box(at(p)), Role.knight, Side.white, colors, lifted: true);
  }

  @override
  bool shouldRepaint(_TrailPreview old) => old.board != board || old.kind != kind || old.t != t;
}

class _WinPreview extends CustomPainter {
  _WinPreview(this.board, this.kind, [this.t]);

  final BoardTheme board;
  final String kind;
  final double? t;

  @override
  void paint(Canvas canvas, Size size) {
    _field(canvas, size, board);
    // Доля круга, которую занимает сам праздник; остальное — пауза.
    final fx = t == null ? 0.45 : (t! * 1.25).clamp(0.0, 1.0);
    final unit = size.height * 0.34;
    // Два короля: слева победитель (белые), справа проигравший.
    final win = Rect.fromCenter(center: Offset(size.width * 0.32, size.height * 0.6), width: unit, height: unit);
    final lose = Rect.fromCenter(center: Offset(size.width * 0.68, size.height * 0.6), width: unit, height: unit);
    final playing = t == null || fx < 1;
    final hideWinner = playing && BoardEffects.drawsWinnerKing(kind);
    final hideLoser = playing && BoardEffects.hidesLoserKing(kind);
    if (!hideWinner) paintPiece(canvas, win, Role.king, Side.white, PieceColors.of(board, Side.white));
    if (!hideLoser) paintPiece(canvas, lose, Role.king, Side.black, PieceColors.of(board, Side.black));
    if (playing) {
      BoardEffects.paintWin(
        canvas,
        size,
        fx,
        kind,
        board,
        unit,
        stage: WinStage(winner: Side.white, winnerKing: win, loserKing: lose),
      );
    }
  }

  @override
  bool shouldRepaint(_WinPreview old) => old.board != board || old.kind != kind || old.t != t;
}

/// Стикеры: картинки из Telegram-набора. Закрытый — силуэт с условием;
/// открытый — по нажатию крупно и кнопка «Поделиться».
class _StickerGrid extends ConsumerWidget {
  const _StickerGrid();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = BoardThemeScope.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 760;
    // Стикеры наборов — только когда набор открыт, до этого они в «Наборах».
    final owned = ref.watch(ownedItemsProvider);
    final stickers = [
      for (final s in kStickers)
        if (s.unlock != UnlockKind.pack || owned.contains(s.id)) s,
    ];
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: wide ? const EdgeInsets.fromLTRB(28, 16, 28, 0) : const EdgeInsets.fromLTRB(16, 14, 16, 0),
          sliver: SliverToBoxAdapter(
            child: Text(context.l10n.stickersAbout, style: body(13.5, color: t.textMuted)),
          ),
        ),
        SliverPadding(
          padding: wide ? EdgeInsets.fromLTRB(28, 14, 28, DuoLayout.scrollEnd(context, 24)) : EdgeInsets.fromLTRB(16, 12, 16, DuoLayout.scrollEnd(context, 24)),
          sliver: SliverGrid.builder(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              // Телефон — три в ряд: стикеры узнаются и мелкими.
              maxCrossAxisExtent: 150,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.7,
            ),
            itemCount: stickers.length,
            itemBuilder: (context, i) => _StickerTile(item: stickers[i]),
          ),
        ),
      ],
    );
  }
}

class _StickerTile extends ConsumerWidget {
  const _StickerTile({required this.item});

  final CollectionItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = BoardThemeScope.of(context);
    final l = context.l10n;
    final isOwned = ref.watch(ownedItemsProvider).contains(item.id);
    final toward = isOwned ? null : ref.watch(progressProvider.select((p) => p.progressToward(item)));
    final season = item.isSeasonal ? ref.watch(activeSeasonProvider) : null;
    final image = StickerImage(item);
    return Semantics(
      button: isOwned,
      label: item.name?.of(context),
      child: Panel(
        padding: const EdgeInsets.all(10),
        // Закрытый — условие целиком: в подписи оно может не уместиться.
        onTap: isOwned
            ? () => showSticker(context, item)
            : () => showToast(context, unlockText(l, item, context.lang, season: season), icon: Icons.lock_rounded),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: isOwned
                  ? image
                  // Силуэт: видно, что там кто-то есть, но не кто именно.
                  : Opacity(
                      opacity: 0.55,
                      child: ColorFiltered(colorFilter: ColorFilter.mode(t.textMuted, BlendMode.srcIn), child: image),
                    ),
            ),
            const SizedBox(height: 6),
            Text(
              isOwned ? (item.name?.of(context) ?? '') : unlockText(l, item, context.lang, season: season),
              textAlign: TextAlign.center,
              style: isOwned ? body(13.5, weight: 800, color: t.text) : body(11.5, color: t.textMuted),
              maxLines: isOwned ? 2 : 3,
              overflow: TextOverflow.ellipsis,
            ),
            if (toward != null) ...[const SizedBox(height: 4), _Toward(done: toward.$1, need: toward.$2)],
          ],
        ),
      ),
    );
  }
}

/// Стикер крупно: подпись, «Поделиться» и — когда собраны все — ссылка на
/// весь набор в Telegram.
Future<void> showSticker(BuildContext context, CollectionItem item) => showAdaptiveSheet<void>(
  context: context,
  // Без этого лист обрезается на 9/16 экрана, и карточка Шумка не влезает.
  scrollControlled: true,
  builder: (context, dialog) => _StickerView(item: item),
);

class _StickerView extends ConsumerStatefulWidget {
  const _StickerView({required this.item});

  final CollectionItem item;

  @override
  ConsumerState<_StickerView> createState() => _StickerViewState();
}

class _StickerViewState extends ConsumerState<_StickerView> {
  final _shareKey = GlobalKey();
  bool _busy = false;

  Future<void> _share() async {
    setState(() => _busy = true);
    try {
      final l = context.l10n;
      final caption = widget.item.name?.of(context) ?? '';
      final theme = BoardThemeScope.of(context);
      final store = ref.read(appConfigProvider).storePageUrl;
      final png = await renderStickerCard(
        item: widget.item,
        theme: theme,
        caption: caption,
        footer: l.stickersCardFooter,
      );
      if (!mounted) return;
      final box = _shareKey.currentContext?.findRenderObject() as RenderBox?;
      final result = await SharePlus.instance.share(
        ShareParams(
          text: l.stickersShareText(caption, store).trim(),
          files: [XFile.fromData(png, mimeType: 'image/png', name: 'chess_${widget.item.key}.png')],
          sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
        ),
      );
      if (!mounted) return;
      // Считаем только настоящие отправки, а не закрытый диалог.
      if (result.status == ShareResultStatus.success) {
        ref.read(analyticsProvider).send(AnalyticsEvent('sticker_share', {'id': widget.item.key}));
      }
    } catch (e, s) {
      FlutterError.reportError(FlutterErrorDetails(exception: e, stack: s, library: 'chess/share'));
      if (mounted) showToast(context, context.l10n.stickersShareFailed, icon: Icons.error_outline_rounded);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    final l = context.l10n;
    final config = ref.watch(appConfigProvider);
    final distribution = config.distribution;
    final appStore = distribution.store == Store.appStore;
    final owned = ref.watch(ownedItemsProvider);
    // Стикер набора — ссылка на пак набора (он открыт целиком вместе с
    // набором). Основной пак — когда собраны все обычные: сезонные не в
    // счёт, их можно собрать только в дни ивентов.
    final fromPack = widget.item.unlock == UnlockKind.pack;
    final packUrl = fromPack ? kPackStickerUrls[widget.item.param] ?? '' : kStickerPackUrl;
    final all =
        fromPack ||
        kStickers.where((s) => !s.isSeasonal && s.unlock != UnlockKind.pack).every((s) => owned.contains(s.id));
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // На низких экранах стикер уменьшается, а кнопки остаются видны.
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 260),
                child: StickerImage(widget.item),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              widget.item.name?.of(context) ?? '',
              textAlign: TextAlign.center,
              style: display(20, color: t.text),
            ),
            const SizedBox(height: 18),
            Center(
              child: FilledButton.icon(
                key: _shareKey,
                onPressed: _busy ? null : _share,
                icon: const Icon(Icons.ios_share_rounded, size: 20),
                label: Text(l.stickersShare),
                style: FilledButton.styleFrom(minimumSize: const Size(220, 48)),
              ),
            ),
            if (all && packUrl.isNotEmpty) ...[
              const SizedBox(height: 10),
              Center(
                child: OutlinedButton.icon(
                  onPressed: () => ref.read(externalLinksProvider).open(packUrl),
                  icon: const Icon(Icons.send_rounded, size: 18),
                  label: Text(l.stickersWholePack),
                  style: OutlinedButton.styleFrom(minimumSize: const Size(220, 44)),
                ),
              ),
            ],
            // Шумок: на Android — в RuStore, на iOS и macOS — в App Store, как
            // только там появится (до этого ссылки нет).
            if (widget.item.id == kBedtimeStickerId && distribution.shumokUrl.isNotEmpty) ...[
              const SizedBox(height: 16),
              _CrossPromo(
                app: 'shumok',
                package: kShumokPackage,
                source: 'sticker_bedtime',
                url: distribution.shumokUrl,
                icon: Icons.nightlight_round,
                text: l.stickersShumokText,
                open: appStore ? l.stickersShumokOpenAppStore : l.stickersShumokOpen,
              ),
            ],
            if (widget.item.id == kNardyStickerId && nardyPromoAt(config, NardyPromoPlace.sticker)) ...[
              const SizedBox(height: 16),
              _CrossPromo(
                app: 'nardy',
                package: kNardyPackage,
                source: 'sticker_mate',
                url: distribution.nardyUrl,
                icon: Icons.casino_rounded,
                text: l.stickersNardyText,
                open: appStore ? l.stickersNardyOpenAppStore : l.stickersNardyOpen,
              ),
            ],
          ],
        ),
      ),
    );
  }
}


/// Спокойная ссылка на нашу другую программу под стикером: Шумок (звуки
/// для сна) — под «Спать пора», Нарды — под «Мат!». Показывается всегда, в
/// том числе тем, у кого программа уже стоит.
class _CrossPromo extends ConsumerWidget {
  const _CrossPromo({
    required this.app,
    required this.package,
    required this.source,
    required this.url,
    required this.icon,
    required this.text,
    required this.open,
  });

  final String app;

  /// Пакет на Android: там ссылка ведёт в магазин, из которого установлены
  /// Шахматы (общий помощник). У Apple — [url] из сборки.
  final String package;
  final String source;
  final String url;
  final IconData icon;
  final String text;
  final String open;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = BoardThemeScope.of(context);
    return Material(
      color: t.surface,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          ref.read(analyticsProvider).send(AnalyticsEvent('cross_promo_click', {'app': app, 'source': source}));
          if (defaultTargetPlatform == TargetPlatform.android) {
            ref.read(storeLinksProvider).open(package);
          } else {
            ref.read(externalLinksProvider).open(url);
          }
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
          child: Row(
            children: [
              Icon(icon, size: 22, color: t.accent),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(text, style: body(13, color: t.textMuted)),
                    const SizedBox(height: 2),
                    Text(open, style: body(14, weight: 700, color: t.accent)),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: t.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

/// «Смотреть» за предмет: пока ролик грузится, на кнопке крутится индикатор
/// и повторное нажатие не запускает второй показ.
class _AdUnlockButton extends ConsumerStatefulWidget {
  const _AdUnlockButton({required this.item});

  final CollectionItem item;

  @override
  ConsumerState<_AdUnlockButton> createState() => _AdUnlockButtonState();
}

class _AdUnlockButtonState extends ConsumerState<_AdUnlockButton> {
  bool _loading = false;

  Future<void> _watch() async {
    setState(() => _loading = true);
    // Нотификатор берём до ролика: если за время показа экран закроется или
    // пересоберётся, награда всё равно должна дойти.
    final progress = ref.read(progressProvider.notifier);
    final RewardOutcome outcome;
    try {
      outcome = await ref.read(adsCoordinatorProvider).showRewarded('style');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
    if (outcome == RewardOutcome.rewarded) progress.unlockStyle(widget.item.id);
    if (!mounted) return;
    if (outcome == RewardOutcome.failed) {
      showToast(context, context.l10n.collectionAdFailed, icon: Icons.wifi_off_rounded);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    return OutlinedButton.icon(
      onPressed: _loading ? null : _watch,
      icon: _loading
          ? SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2, color: t.accent))
          : const Icon(Icons.play_circle_outline_rounded, size: 18),
      label: Text(_loading ? context.l10n.adLoading : context.l10n.collectionWatch, maxLines: 1),
      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(40)),
    );
  }
}

/// Превью армии: уголок доски, чёрные сверху, белые снизу.
class _ArmyPreview extends ConsumerWidget {
  const _ArmyPreview({required this.board, required this.army});

  final BoardTheme board;
  final String army;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Полная армия, если уже загружена (выбрана), иначе — лёгкое превью.
    final full = army == 'classic' ? null : ref.watch(armyArtProvider(army)).value;
    final art = full ?? (army == 'classic' ? null : ref.watch(armyPreviewProvider(army)).value);
    final theme = art == null ? board.classic : board.withCosmetics(pieceArt: art);
    return CustomPaint(painter: _ArmyPainter(theme));
  }
}

class _ArmyPainter extends CustomPainter {
  _ArmyPainter(this.t);

  final BoardTheme t;

  static const _rows = [
    [(Side.black, Role.rook), (Side.black, Role.king), (Side.black, Role.knight)],
    [(Side.white, Role.knight), (Side.white, Role.queen), (Side.white, Role.pawn)],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final cell = min(size.width / 3, size.height / 2);
    final origin = Offset((size.width - cell * 3) / 2, (size.height - cell * 2) / 2);
    for (var r = 0; r < 2; r++) {
      for (var c = 0; c < 3; c++) {
        final rect = (origin + Offset(c * cell, r * cell)) & Size.square(cell);
        canvas.drawRect(rect.inflate(0.3), Paint()..color = (r + c).isEven ? t.squareLight : t.squareDark);
        final (side, role) = _rows[r][c];
        paintPiece(canvas, rect, role, side, PieceColors.of(t, side));
      }
    }
  }

  @override
  bool shouldRepaint(_ArmyPainter old) => old.t.pieceArt != t.pieceArt || old.t.id != t.id;
}
