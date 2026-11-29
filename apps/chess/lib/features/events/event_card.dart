import 'dart:math';

import 'package:chess/app/theme.dart';
import 'package:chess/app/widgets.dart';
import 'package:chess/core/analytics/analytics.dart';
import 'package:chess/features/board/board_theme.dart';
import 'package:chess/features/events/seasonal_events.dart';
import 'package:chess/features/progress/progress_provider.dart';
import 'package:chess/features/progress/sticker_image.dart';
import 'package:chess/features/progress/styles_catalog.dart';
import 'package:chess/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Карточка идущего ивента: название, сколько заданий выполнено и сколько
/// дней осталось. Нет ивента — ничего не рисует.
class EventCard extends ConsumerWidget {
  const EventCard({super.key, this.textSize = 15, this.smallSize = 13});

  final double textSize;
  final double smallSize;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final season = ref.watch(activeSeasonProvider);
    if (season == null) return const SizedBox.shrink();
    final t = BoardThemeScope.of(context);
    final lang = context.lang;
    final sp = ref.watch(progressProvider.select((p) => p.seasonFor(season)));
    final total = season.event.quests.length;
    final done = season.event.quests.where((q) => sp.done.contains(q.id)).length;
    final summary = done == total
        ? EventTexts.allDone.get(lang)
        : '${EventTexts.progress(done, total, lang)} · ${daysLeftText(season.daysLeft(eventClock()), lang)}';
    final winter = season.event.id == 'newyear' ? ref.watch(themesProvider)['winter'] : null;
    if (winter != null) {
      return _WinterBanner(
        theme: winter,
        title: season.event.title.get(lang),
        detail: summary,
        titleSize: textSize + 1,
        detailSize: smallSize,
        progress: total == 0 ? 1 : done / total,
        onTap: () => showEventDialog(context, ref, season),
      );
    }
    return Panel(
      color: t.accentText.withValues(alpha: 0.14),
      onTap: () => showEventDialog(context, ref, season),
      child: Row(
        children: [
          SizedBox.square(dimension: 56, child: _EventSticker(season.event)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(season.event.title.get(lang), style: body(textSize + 1, weight: 800, color: t.text)),
                const SizedBox(height: 2),
                Text(summary, style: body(smallSize, color: t.textMuted)),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: total == 0 ? 1.0 : done / total,
                    minHeight: 4,
                    color: t.accentText,
                    backgroundColor: t.background,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(Icons.chevron_right_rounded, color: t.textMuted),
        ],
      ),
    );
  }
}

/// Окно ивента: описание и задания с наградами и прогрессом.
Future<void> showEventDialog(BuildContext context, WidgetRef ref, Season season) {
  ref.read(analyticsProvider).send(AnalyticsEvent('event_open', {'id': season.key}));
  return showDialog<void>(useRootNavigator: false, context: context, builder: (context) => const _EventDialog());
}

class _EventDialog extends ConsumerWidget {
  const _EventDialog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = BoardThemeScope.of(context);
    final lang = context.lang;
    final season = ref.watch(activeSeasonProvider);
    final close = FilledButton(onPressed: () => Navigator.pop(context), child: Text(EventTexts.gotIt.get(lang)));
    if (season == null) {
      return AlertDialog(scrollable: true, title: Text(EventTexts.unavailable.get(lang)), actions: [close]);
    }
    final e = season.event;
    final sp = ref.watch(progressProvider.select((p) => p.seasonFor(season)));
    final winter = e.id == 'newyear' ? ref.watch(themesProvider)['winter'] : null;
    final days = daysLeftText(season.daysLeft(eventClock()), lang);
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      title: Row(
        children: [
          SizedBox.square(dimension: 44, child: _EventSticker(e)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(e.title.get(lang), style: display(20, color: t.text)),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: _ScrollHint(
          key: ValueKey(season.key),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (winter != null) ...[
                _WinterBanner(
                  theme: winter,
                  title: '${EventTexts.board.get(lang)} «${winter.displayName(lang)}»',
                  detail: days,
                  titleSize: 15,
                  detailSize: 13,
                ),
                const SizedBox(height: 12),
              ],
              Text(e.blurb.get(lang), style: body(14, color: t.text)),
              if (winter == null) ...[
                const SizedBox(height: 6),
                Text(days, style: body(13, weight: 700, color: t.accentText)),
              ],
              const SizedBox(height: 16),
              for (final q in e.quests) ...[
                _QuestRow(
                  quest: q,
                  done: sp.done.contains(q.id),
                  earnedHints: sp.hintRewards.contains(q.id),
                  // «Все задания» — по выполненным остальным.
                  progress: q.kind == QuestKind.all
                      ? e.quests.where((x) => x.kind != QuestKind.all && sp.done.contains(x.id)).length
                      : sp.count(q.kind),
                  need: q.kind == QuestKind.all ? e.quests.where((x) => x.kind != QuestKind.all).length : q.count,
                ),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 4),
              Text(EventTexts.note.get(lang), style: body(12.5, color: t.textMuted)),
            ],
          ),
        ),
      ),
      actions: [close],
    );
  }
}

/// Превью соответствует доске из коллекции, даже если игрок выбрал другую тему.
class _WinterBanner extends StatelessWidget {
  const _WinterBanner({
    required this.theme,
    required this.title,
    required this.detail,
    required this.titleSize,
    required this.detailSize,
    this.onTap,
    this.progress,
  });

  final BoardTheme theme;
  final String title;
  final String detail;
  final double titleSize;
  final double detailSize;
  final VoidCallback? onTap;
  final double? progress;

  @override
  Widget build(BuildContext context) {
    const snow = Color(0xFFBBDDEB);
    const night = Color(0xFF132A43);
    return Material(
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF254865), night],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: snow.withValues(alpha: 0.45)),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    ThemeSwatch(theme: theme, size: 52),
                    const Positioned(top: -6, right: -7, child: Icon(Icons.ac_unit_rounded, color: snow, size: 19)),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: body(titleSize, weight: 800, color: Colors.white)),
                      const SizedBox(height: 3),
                      Text(detail, style: body(detailSize, color: snow)),
                      if (progress case final value?) ...[
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: value,
                          minHeight: 4,
                          color: snow,
                          backgroundColor: night,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ],
                    ],
                  ),
                ),
                if (onTap != null)
                  const Padding(
                    padding: EdgeInsets.only(left: 6),
                    child: Icon(Icons.chevron_right_rounded, color: snow),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Прокрутка, которая видна сразу: полоса прокрутки на месте всегда, а
/// низ гаснет, пока под ним есть ещё задания. Иначе на телефоне окно
/// обрезается по последней карточке, и не понять, что дальше есть ещё.
class _ScrollHint extends StatefulWidget {
  const _ScrollHint({super.key, required this.child});

  final Widget child;

  @override
  State<_ScrollHint> createState() => _ScrollHintState();
}

class _ScrollHintState extends State<_ScrollHint> {
  final _controller = ScrollController();
  bool _more = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _controller.hasClients) _update(_controller.position);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool _update(ScrollMetrics m) {
    final more = m.extentAfter > 1;
    if (more != _more) {
      // Метрики приходят и во время раскладки — перестраиваемся после кадра.
      if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() => _more = more);
        });
      } else {
        setState(() => _more = more);
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => NotificationListener<ScrollMetricsNotification>(
        onNotification: (n) => _update(n.metrics),
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) => _update(n.metrics),
          child: Scrollbar(
            controller: _controller,
            thumbVisibility: true,
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (r) {
                final fade = r.height <= 0 ? 0.0 : (56 / r.height).clamp(0.0, 0.4);
                return LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    const Color(0xFFFFFFFF),
                    const Color(0xFFFFFFFF),
                    _more ? const Color(0x00FFFFFF) : const Color(0xFFFFFFFF),
                  ],
                  stops: [0, 1 - fade, 1],
                ).createShader(r);
              },
              child: SingleChildScrollView(
                controller: _controller,
                // Место под полосу прокрутки, чтобы она не легла на карточки.
                padding: const EdgeInsets.only(right: 12),
                child: widget.child,
              ),
            ),
          ),
        ),
      );
}

/// Стикер ивента — всегда цветной: это лицо праздника, а не награда.
class _EventSticker extends StatelessWidget {
  const _EventSticker(this.event);

  final SeasonalEvent event;

  @override
  Widget build(BuildContext context) {
    final item = collectionItem(event.sticker);
    return item == null ? const SizedBox.shrink() : StickerImage(item);
  }
}

class _QuestRow extends ConsumerWidget {
  const _QuestRow({
    required this.quest,
    required this.done,
    required this.earnedHints,
    required this.progress,
    required this.need,
  });

  final EventQuest quest;
  final bool done;
  final bool earnedHints;
  final int progress;
  final int need;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = BoardThemeScope.of(context);
    final lang = context.lang;
    final item = collectionItem(quest.reward);
    final owned = ref.watch(progressProvider.select((p) => p.owns(quest.reward)));
    final themes = ref.watch(themesProvider);
    final givesHints = done ? earnedHints : owned;
    final board = item?.kind == CollectionKind.board ? themes[quest.reward] : null;
    // Предмет уже есть, а задание не выполнено — наградой будут подсказки.
    final reward = givesHints
        ? EventTexts.hints(kQuestRepeatHints).get(lang)
        : '${_kindWord(item?.kind).get(lang)} «${collectionItemName(quest.reward, themes, lang)}»';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: done ? t.accentText.withValues(alpha: 0.14) : t.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          if (givesHints)
            Icon(Icons.lightbulb_outline_rounded, color: t.accentText, size: 26)
          else if (board != null)
            ThemeSwatch(theme: board, size: 32)
          else if (item?.kind == CollectionKind.sticker)
            SizedBox.square(dimension: 32, child: StickerImage(item!))
          else
            Icon(_kindIcon(item?.kind), color: t.accentText, size: 26),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(questText(quest, lang), style: body(14.5, weight: 800, color: t.text)),
                Text('${EventTexts.reward.get(lang)}: $reward', style: body(12.5, color: t.textMuted)),
                if (!done) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            value: need <= 0 ? 1.0 : (progress / need).clamp(0.0, 1.0),
                            minHeight: 4,
                            color: t.accentText,
                            backgroundColor: t.background,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text('${min(progress, need)} / $need', style: body(11.5, weight: 700, color: t.textMuted)),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (done) ...[const SizedBox(width: 8), Icon(Icons.check_circle_rounded, color: t.accentText, size: 24)],
        ],
      ),
    );
  }
}

Tr _kindWord(CollectionKind? k) => switch (k) {
      CollectionKind.pack => const Tr('набор', 'pack'),
      CollectionKind.board => const Tr('доска', 'board'),
      CollectionKind.pieces => const Tr('фигуры', 'pieces'),
      CollectionKind.trail => const Tr('след хода', 'move trail'),
      CollectionKind.win => const Tr('эффект победы', 'victory effect'),
      CollectionKind.sticker => const Tr('стикер', 'sticker'),
      _ => const Tr('предмет', 'item'),
    };

IconData _kindIcon(CollectionKind? k) => switch (k) {
      CollectionKind.pack => Icons.auto_awesome_mosaic_rounded,
      CollectionKind.board => Icons.grid_view_rounded,
      CollectionKind.pieces => Icons.castle_outlined,
      CollectionKind.trail => Icons.auto_awesome_outlined,
      CollectionKind.win => Icons.celebration_outlined,
      CollectionKind.sticker => Icons.emoji_emotions_outlined,
      _ => Icons.redeem_rounded,
    };
