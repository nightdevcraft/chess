import 'package:chess/app/backdrop.dart';
import 'package:chess/app/nav/app_nav.dart';
import 'package:chess/app/nav/app_route.dart';
import 'package:chess/app/nav/duo_frame.dart';
import 'package:chess/app/theme.dart';
import 'package:chess/app/widgets.dart';
import 'package:chess/core/remote_config/app_update.dart';
import 'package:chess/features/board/board_scene.dart';
import 'package:chess/features/board/board_theme.dart';
import 'package:chess/features/board/board_view.dart';
import 'package:chess/features/content/tips.dart';
import 'package:chess/features/events/event_card.dart';
import 'package:chess/features/game/abandon.dart';
import 'package:chess/features/game/game_screen.dart';
import 'package:chess/features/game/match_store.dart';
import 'package:chess/features/menu/daily_reward.dart';
import 'package:chess/features/menu/home_list.dart';
import 'package:chess/features/menu/menu_screen.dart';
import 'package:chess/features/menu/update_banner.dart';
import 'package:chess/features/progress/progress_provider.dart';
import 'package:chess/features/progress/styles_catalog.dart';
import 'package:chess/features/settings/game_settings.dart';
import 'package:chess/l10n/l10n.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// «Играть» на планшете и десктопе: новая партия, незаконченные партии,
/// награда дня и совет — сразу на экране, без всплывающих окон.
class PlayHome extends ConsumerStatefulWidget {
  const PlayHome({super.key});

  @override
  ConsumerState<PlayHome> createState() => _PlayHomeState();
}

class _PlayHomeState extends ConsumerState<PlayHome> {
  bool _duo = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => maybeShowDaily(context, ref));
  }

  Future<void> _game(MatchStart start) async {
    if (!await confirmAbandon(context, ref, start) || !mounted) return;
    await navOf(context).push(GameRoute(start));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    final l = context.l10n;
    final p = ref.watch(progressProvider);
    final tip = tipOfDay().of(context);
    ref.watch(savedMatchesTickProvider);
    final saved = _SavedMatch.read(ref.watch(matchStoreProvider).load());
    final savedDuo = _SavedMatch.read(ref.watch(duoMatchStoreProvider).load());
    final newGame = _NewGameCard(
      duo: _duo,
      onDuo: (v) => setState(() => _duo = v),
      onStart: (start) => _game(start),
    );
    final side = <Widget>[
      if (ref.watch(updateBannerProvider) != null) const UpdateBanner(),
      if (ref.watch(activeSeasonProvider) != null) const EventCard(),
      if (saved != null)
        _SavedCard(saved: saved, onContinue: () => _game(const ResumeMatch())),
      if (savedDuo != null)
        _SavedCard(saved: savedDuo, onContinue: () => _game(const ResumeMatch(duo: true))),
      Panel(
        padding: const EdgeInsets.all(18),
        child: TipOfDay(tip: tip),
      ),
    ];
    return Scaffold(
      body: Backdrop(
        child: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, box) {
            final twoColumns = box.maxWidth >= 820;
            return HomeList(
              padding: EdgeInsets.fromLTRB(32, 28, 32, DuoLayout.scrollEnd(context, 24)),
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l.playTitle, style: headline(t, 32, color: t.text)),
                          const SizedBox(height: 4),
                          Text(l.playSubtitle,
                              style: body(15, color: t.textMuted)),
                        ],
                      ),
                    ),
                    _Stat(label: l.playRating, value: '${p.rating.round()}'),
                    const SizedBox(width: 10),
                    _Stat(label: l.playStreak, value: '${p.streak}', accent: true),
                  ],
                ),
                const SizedBox(height: 22),
                if (twoColumns)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 135, child: newGame),
                      const SizedBox(width: 20),
                      Expanded(
                        flex: 100,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const _DailyCard(),
                            const SizedBox(height: 16),
                            for (final w in side) ...[w, const SizedBox(height: 16)],
                          ],
                        ),
                      ),
                    ],
                  )
                else ...[
                  const _DailyCard(),
                  const SizedBox(height: 16),
                  newGame,
                  const SizedBox(height: 16),
                  for (final w in side) ...[w, const SizedBox(height: 16)],
                ],
              ],
            );
          },
        ),
      ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, this.accent = false});

  final String label;
  final String value;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(color: t.surface, borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(label, style: body(12, weight: 600, color: t.textMuted)),
            Text(value, style: body(20, weight: 800, color: accent ? t.accentText : t.text)),
          ],
        ),
      ),
    );
  }
}

class _NewGameCard extends ConsumerWidget {
  const _NewGameCard({required this.duo, required this.onDuo, required this.onStart});

  final bool duo;
  final ValueChanged<bool> onDuo;
  final ValueChanged<MatchStart> onStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = BoardThemeScope.of(context);
    final p = ref.watch(progressProvider);
    final settings = ref.watch(gameSettingsProvider);
    final l10n = context.l10n;
    void pick(BotLevel l) {
      onDuo(false);
      ref.read(gameSettingsProvider.notifier).update((s) => s.copyWith(level: l));
    }

    return Panel(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(l10n.menuNewGame, style: display(20, color: t.text))),
              SegmentedButton<String>(
                segments: [
                  ButtonSegment(value: 'white', label: Text(l10n.menuSideWhite)),
                  ButtonSegment(value: 'random', label: Text(l10n.menuSideRandom)),
                  ButtonSegment(value: 'black', label: Text(l10n.menuSideBlack)),
                ],
                selected: {settings.sideChoice},
                showSelectedIcon: false,
                onSelectionChanged: (v) => ref
                    .read(gameSettingsProvider.notifier)
                    .update((s) => s.copyWith(sideChoice: v.first)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(sideAbout(l10n, settings.sideChoice), style: body(14, color: t.textMuted)),
          const SizedBox(height: 16),
          for (final l in BotLevel.values) ...[
            _Option(
              selected: !duo && settings.level == l,
              title: levelTitle(l10n, l),
              subtitle: levelAbout(l10n, l),
              trailing: '${p.stats(l).wins} : ${p.stats(l).losses}',
              onTap: () => pick(l),
            ),
            const SizedBox(height: 10),
          ],
          _Option(
            selected: duo,
            icon: Icons.people_outline_rounded,
            title: l10n.menuDuo,
            subtitle: l10n.menuDuoAbout,
            onTap: () => onDuo(true),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              FilledButton(
                onPressed: () => onStart(
                  duo ? const NewMatch(BotLevel.amateur, duo: true) : NewMatch(settings.level),
                ),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(220, 56),
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                ),
                child: Text(l10n.playStart),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  duo ? l10n.playDuoFirstMove : l10n.playFirstMove,
                  style: body(13, color: t.textMuted),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
    this.icon,
  });

  final bool selected;
  final String title;
  final String subtitle;
  final String? trailing;
  final IconData? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? t.accentText.withValues(alpha: 0.1) : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected ? t.accentText : t.textMuted.withValues(alpha: 0.25),
          ),
        ),
        child: InkWell(
          customBorder: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                if (icon != null)
                  Icon(icon, color: t.accentText, size: 22)
                else
                  Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selected ? t.accentText : t.textMuted.withValues(alpha: 0.6),
                        width: selected ? 6 : 2,
                      ),
                    ),
                  ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: body(16, weight: 800, color: t.text)),
                      const SizedBox(height: 2),
                      Text(subtitle, style: body(13, color: t.textMuted)),
                    ],
                  ),
                ),
                if (trailing != null)
                  Text(trailing!, style: body(14, weight: 700, color: t.textMuted)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Что известно о сохранённой партии — для карточки «Продолжить».
final class _SavedMatch {
  const _SavedMatch({
    required this.game,
    required this.viewer,
    required this.duo,
    required this.level,
  });

  final ChessGame game;
  final Side viewer;
  final bool duo;
  final BotLevel level;

  int get turn => game.position.fullmoves;

  String title(AppLocalizations l) => duo ? l.menuDuo : levelTitle(l, level);

  static _SavedMatch? read(Map<String, Object?>? json) {
    if (json == null) return null;
    try {
      final game = ChessGame.fromJson((json['game']! as Map).cast<String, Object?>());
      if (game.isOver) return null;
      final duo = json['duo'] == true;
      return _SavedMatch(
        game: game,
        viewer: duo ? game.turn : Side.values.byName(json['human']! as String),
        duo: duo,
        level: BotLevel.values.byName(json['level']! as String),
      );
    } catch (_) {
      return null;
    }
  }
}

class _SavedCard extends StatelessWidget {
  const _SavedCard({required this.saved, required this.onContinue});

  final _SavedMatch saved;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    final l = context.l10n;
    final last = saved.game.lastMove;
    return Panel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(l.playSavedHeader,
                    style: body(12, weight: 800, color: t.accentText).copyWith(letterSpacing: 0.6)),
              ),
              Text(l.playSavedMove(saved.turn), style: body(13, color: t.textMuted)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              SizedBox(
                width: 140,
                height: 140,
                child: IgnorePointer(
                  child: BoardView(
                    scene: BoardScene(
                      position: saved.game.position,
                      human: saved.viewer,
                      lastMove: last == null ? null : (last.from, last.to),
                    ),
                    theme: t,
                    interactive: false,
                    reduceMotion: true,
                    coordinates: false,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(saved.title(l), style: body(16, weight: 800, color: t.text)),
                    const SizedBox(height: 4),
                    Text(
                      saved.viewer == Side.white ? l.gameYouPlayWhite : l.gameYouPlayBlack,
                      style: body(13, color: t.textMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Кнопка отдельной строкой: рядом с мини-доской колонка слишком узкая.
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: onContinue,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(horizontal: 28),
              ),
              child: Text(l.playContinue, maxLines: 1, softWrap: false),
            ),
          ),
        ],
      ),
    );
  }
}

class _DailyCard extends ConsumerWidget {
  const _DailyCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = BoardThemeScope.of(context);
    final p = ref.watch(progressProvider);
    final d = p.daily(DateTime.now());
    final l = context.l10n;
    final rare = nextRewardItem(ref.watch(ownedItemsProvider), UnlockKind.daily) != null;
    return Panel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  d.available ? l.playDailyTitle(d.day) : l.playDailyClaimed,
                  style: body(15, weight: 800, color: t.text),
                ),
              ),
              if (d.available)
                FilledButton(
                  onPressed: () => showDailyReward(context, ref),
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                  child: Text(l.playDailyClaim),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var i = 1; i <= 7; i++) ...[
                if (i > 1) const SizedBox(width: 6),
                Expanded(
                  child: Container(
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      color: i == d.day && d.available
                          ? t.accentText
                          : i < d.day || (i == d.day && !d.available)
                              ? t.accentText.withValues(alpha: 0.3)
                              : t.background,
                    ),
                    child: i == 7 && rare
                        ? Icon(
                            Icons.card_giftcard_rounded,
                            size: 18,
                            color: i == d.day && d.available ? t.onButton : t.accentText,
                          )
                        : Text(
                            '+${kDailyHints[i - 1]}',
                            style: body(13, weight: 800, color: i == d.day && d.available ? t.onButton : t.text),
                          ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
