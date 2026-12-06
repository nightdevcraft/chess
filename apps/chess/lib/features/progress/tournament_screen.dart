import 'package:chess/app/nav/app_nav.dart';
import 'package:chess/app/nav/app_route.dart';
import 'package:chess/app/nav/duo_frame.dart';
import 'package:chess/app/theme.dart';
import 'package:chess/app/widgets.dart';
import 'package:chess/features/board/board_theme.dart';
import 'package:chess/features/game/game_screen.dart';
import 'package:chess/features/game/match_store.dart';
import 'package:chess/features/progress/progress.dart';
import 'package:chess/features/progress/progress_provider.dart';
import 'package:chess/l10n/l10n.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Турнир недели: пять партий против «Мастера», три победы — приз.
class TournamentScreen extends ConsumerWidget {
  const TournamentScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = BoardThemeScope.of(context);
    final l = context.l10n;
    final p = ref.watch(progressProvider);
    final week = weekId(DateTime.now());
    final tt = p.tournament != null && p.tournament!.week == week ? p.tournament! : Tournament(week: week);
    ref.watch(savedMatchesTickProvider);
    final saved = ref.watch(tournamentMatchStoreProvider).load() != null;
    final now = DateTime.now();
    final daysLeft = 8 - now.weekday;
    return Scaffold(
      appBar: AppBar(title: Text(l.tournamentTitle), leading: shellLeading(context)),
      body: ReadableWidth(
        maxWidth: 640,
        child: ListView(
          padding: EdgeInsets.fromLTRB(20, 8, 20, DuoLayout.scrollEnd(context, 24)),
          children: [
            Text(l.tournamentAbout, style: body(15, color: t.text)),
            const SizedBox(height: 6),
            Text(l.tournamentDaysLeft(daysLeft), style: body(13, color: t.textMuted)),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < Tournament.games; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: _Slot(index: i, t: tt),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            if (tt.won && !tt.claimed)
              SectionButton(
                child: FilledButton(
                  onPressed: () => ref.read(progressProvider.notifier).claimTournament(),
                  child: Text(l.tournamentClaim),
                ),
              )
            else if (tt.won)
              Text(
                l.tournamentWon,
                textAlign: TextAlign.center,
                style: body(15, weight: 700, color: t.accentText),
              )
            else if (tt.finished)
              Text(
                l.tournamentLost,
                textAlign: TextAlign.center,
                style: body(15, weight: 700, color: t.textMuted),
              )
            else
              SectionButton(
                child: FilledButton(
                  onPressed: () => navOf(context).push(
                    GameRoute(
                      saved ? const ResumeMatch(tournament: true) : const NewMatch(BotLevel.master, tournament: true),
                    ),
                  ),
                  child: Text(saved ? l.tournamentContinue : l.tournamentGameOf(tt.played + 1, Tournament.games)),
                ),
              ),
            const SizedBox(height: 16),
            Panel(
              child: Text(l.tournamentNote, style: body(13, color: t.textMuted)),
            ),
          ],
        ),
      ),
    );
  }
}

class _Slot extends StatelessWidget {
  const _Slot({required this.index, required this.t});

  final int index;
  final Tournament t;

  @override
  Widget build(BuildContext context) {
    final th = BoardThemeScope.of(context);
    final played = index < t.played;
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: played ? th.accentText.withValues(alpha: 0.25) : th.surface,
        border: Border.all(color: index == t.played ? th.accentText : Colors.transparent, width: 2),
      ),
      alignment: Alignment.center,
      child: Text('${index + 1}', style: body(15, weight: 800, color: th.text)),
    );
  }
}
