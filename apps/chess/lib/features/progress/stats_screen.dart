import 'package:chess/app/nav/app_nav.dart';
import 'package:chess/app/nav/duo_frame.dart';
import 'package:chess/app/theme.dart';
import 'package:chess/app/widgets.dart';
import 'package:chess/core/ads/ad_banner.dart';
import 'package:chess/features/board/board_theme.dart';
import 'package:chess/features/menu/menu_screen.dart';
import 'package:chess/features/progress/achievements.dart';
import 'package:chess/features/progress/progress_provider.dart';
import 'package:chess/l10n/l10n.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = BoardThemeScope.of(context);
    final l10n = context.l10n;
    final p = ref.watch(progressProvider);
    final winRate = p.played == 0 ? 0 : (100 * p.wins / p.played).round();
    return Scaffold(
      // Баннер только на списках, где не играют.
      bottomNavigationBar: const AdBanner(placement: 'stats'),
      appBar: AppBar(title: Text(l10n.statsTitle), leading: shellLeading(context)),
      body: LayoutBuilder(
        builder: (context, box) {
          final summary = <Widget>[
            Row(
              children: [
                _Big(value: '${p.rating.round()}', label: l10n.statsRating),
                const SizedBox(width: 10),
                _Big(value: '${p.played}', label: l10n.statsGames),
                const SizedBox(width: 10),
                _Big(value: '$winRate%', label: l10n.statsWinRate),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _Big(value: '${p.streak}', label: l10n.statsStreak),
                const SizedBox(width: 10),
                _Big(value: '${p.bestStreak}', label: l10n.statsBestStreak),
                const SizedBox(width: 10),
                _Big(value: '${p.hints}', label: l10n.statsHints),
              ],
            ),
            SectionHeader(l10n.statsByLevel),
            for (final l in BotLevel.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Panel(
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(levelTitle(l10n, l), style: body(15, weight: 800, color: t.text)),
                      ),
                      _Cell('${p.stats(l).wins}', l10n.statsWins),
                      _Cell('${p.stats(l).losses}', l10n.statsLosses),
                      _Cell('${p.stats(l).marsWins}', l10n.statsMars),
                      _Cell('${p.stats(l).draws}', l10n.statsDraws),
                    ],
                  ),
                ),
              ),
          ];
          final achievements = <Widget>[
            SectionHeader(l10n.statsAchievements(p.achievements.length, kAchievements.length)),
            for (final a in kAchievements) _AchievementRow(achievement: a, earned: p.achievements.contains(a.id)),
          ];
          if (box.maxWidth < 900) {
            return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [...summary, ...achievements]);
          }
          // Планшет и десктоп: цифры слева, достижения справа.
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(28, 0, 28, DuoLayout.scrollEnd(context, 24)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: summary),
                ),
                const SizedBox(width: 28),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: achievements),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Big extends StatelessWidget {
  const _Big({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    return Expanded(
      child: Panel(
        child: Column(
          children: [
            Text(value, style: display(22, color: t.text)),
            const SizedBox(height: 2),
            Text(
              label,
              style: body(12, color: t.textMuted),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell(this.value, this.label);

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    return SizedBox(
      width: 56,
      child: Column(
        children: [
          Text(value, style: body(15, weight: 800, color: t.text)),
          Text(label, style: body(10.5, color: t.textMuted)),
        ],
      ),
    );
  }
}

class _AchievementRow extends StatelessWidget {
  const _AchievementRow({required this.achievement, required this.earned});

  final Achievement achievement;
  final bool earned;

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    final hidden = achievement.secret && !earned;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        earned ? Icons.emoji_events_rounded : Icons.emoji_events_outlined,
        color: earned ? t.accentText : t.textMuted.withValues(alpha: 0.5),
      ),
      title: Text(hidden ? context.l10n.statsSecret : achievement.title.of(context)),
      subtitle: Text(hidden ? context.l10n.statsSecretHint : achievement.description.of(context)),
    );
  }
}
