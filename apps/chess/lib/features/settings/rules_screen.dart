import 'package:chess/app/nav/app_nav.dart';
import 'package:chess/app/nav/duo_frame.dart';
import 'package:chess/app/theme.dart';
import 'package:chess/app/widgets.dart';
import 'package:chess/features/board/board_theme.dart';
import 'package:chess/features/content/glossary.dart';
import 'package:chess/features/content/notation.dart';
import 'package:chess/l10n/l10n.dart';
import 'package:flutter/material.dart';

/// Правила шахмат — справка.
class RulesScreen extends StatelessWidget {
  const RulesScreen({super.key});

  static const _sections = <(Tr, Tr)>[
    (
      Tr('Цель', 'Goal'),
      Tr(
        'Поставить мат: напасть на короля соперника так, чтобы ему некуда было уйти и нечем закрыться. Короля не берут — партия заканчивается матом.',
        "Checkmate: attack your opponent's king so that it has no escape and nothing can block. The king is never captured: the game ends at mate.",
      ),
    ),
    (
      Tr('Доска и начало', 'Board and setup'),
      Tr(
        'Доска 8 на 8, у каждого 16 фигур: король, ферзь, две ладьи, два слона, два коня и восемь пешек. Правая нижняя клетка у каждого игрока светлая. Белые ходят первыми, дальше по очереди.',
        'An 8×8 board; each player has 16 pieces: a king, a queen, two rooks, two bishops, two knights and eight pawns. '
            'Each player has a light square in their bottom-right corner. White moves first, then players alternate.',
      ),
    ),
    (
      Tr('Как ходят фигуры', 'How pieces move'),
      Tr(
        'Ладья — по вертикали и горизонтали на любое расстояние. Слон — по диагонали. Ферзь — как ладья и слон вместе. Король — на одну клетку в любую сторону. '
            'Конь — буквой «Г»: две клетки в одну сторону и одну вбок, перепрыгивая через фигуры. Фигуры бьют, вставая на клетку фигуры соперника.',
        'The rook moves any distance along ranks and files; the bishop along diagonals; the queen like both. The king moves one square in any direction. '
            'The knight jumps in an L-shape: two squares one way and one to the side, over other pieces. Pieces capture by moving onto an enemy piece.',
      ),
    ),
    (
      Tr('Пешка', 'The pawn'),
      Tr(
        'Пешка ходит на одну клетку вперёд, из начального положения — можно на две. Бьёт наискосок вперёд. Дойдя до последней горизонтали, становится ферзём, ладьёй, слоном или конём — по выбору игрока.',
        'A pawn moves one square forward, or two from its starting square. It captures diagonally forward. '
            'On reaching the last rank it becomes a queen, rook, bishop or knight of the player’s choice.',
      ),
    ),
    (
      Tr('Шах и мат', 'Check and mate'),
      Tr(
        'Шах — нападение на короля. Под шахом нужно сразу защититься: уйти королём, закрыться или взять нападающую фигуру. Ходить так, чтобы свой король оказался под шахом, нельзя. Если защититься нечем — это мат.',
        'Check is an attack on the king. In check you must respond at once: move the king, block, or capture the attacker. '
            'You may never leave your own king in check. If there is no defence, it is checkmate.',
      ),
    ),
    (
      Tr('Рокировка', 'Castling'),
      Tr(
        'Король идёт на две клетки к ладье, а ладья встаёт рядом с ним с другой стороны. Можно, если король и эта ладья ещё не ходили, между ними пусто, король не под шахом и не проходит через битое поле. '
            'В приложении нажмите на короля, а потом на клетку через одну.',
        'The king moves two squares toward a rook, and the rook jumps to the square on its other side. '
            'Allowed if neither has moved, the squares between are empty, and the king is not in check and does not pass through an attacked square. '
            'In the app, tap the king and then the square two steps away.',
      ),
    ),
    (
      Tr('Взятие на проходе', 'En passant'),
      Tr(
        'Если пешка соперника прыгнула на две клетки и встала рядом с вашей пешкой, её можно взять так, будто она сходила на одну. Только сразу, следующим ходом.',
        "If an enemy pawn advances two squares and lands beside your pawn, you may capture it as if it had moved one square. Only on the very next move.",
      ),
    ),
    (
      Tr('Ничья', 'Draws'),
      Tr(
        'Пат: у игрока нет ни одного хода, но его король не под шахом. Ничья и при троекратном повторении позиции, после 50 ходов без взятий и ходов пешками, и когда мат поставить нечем (например, король против короля). '
            'В приложении все эти ничьи засчитываются сразу.',
        'Stalemate: the player to move has no legal move but is not in check. A game is also drawn by threefold repetition, '
            'after 50 moves without a capture or pawn move, and when neither side can mate (e.g. king against king). The app applies these draws automatically.',
      ),
    ),
    (
      Tr('Компьютер', 'The computer'),
      Tr(
        'Соперник — шахматная программа Stockfish. На уровнях «Новичок» и «Любитель» она играет вполсилы и ошибается нарочно, «Мастер» играет заметно сильнее. Подсказка — ход Stockfish в полную силу.',
        'Your opponent is the Stockfish chess engine. As the Novice and the Amateur it holds back and makes deliberate mistakes; the Master plays much stronger. '
            "A hint is Stockfish's move at full strength.",
      ),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    final l = context.l10n;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l.rulesTitle),
          leading: shellLeading(context),
          bottom: TabBar(
            labelColor: t.text,
            unselectedLabelColor: t.textMuted,
            indicatorColor: t.accentText,
            dividerColor: Colors.transparent,
            labelStyle: body(15, weight: 800),
            unselectedLabelStyle: body(15, weight: 600),
            tabs: [
              Tab(text: l.rulesTabRules),
              Tab(text: l.rulesTabGlossary),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            ReadableWidth(
              maxWidth: 760,
              child: ListView(
                padding: EdgeInsets.fromLTRB(20, 16, 20, DuoLayout.scrollEnd(context, 32)),
                children: [
                  for (final (title, text) in _sections) ...[
                    Text(title.of(context), style: display(17, color: t.text)),
                    const SizedBox(height: 6),
                    Text(text.of(context), style: body(15, color: t.text).copyWith(height: 1.45)),
                    const SizedBox(height: 20),
                  ],
                ],
              ),
            ),
            const _Glossary(),
          ],
        ),
      ),
    );
  }
}

/// Словарь: поиск и термины по алфавиту языка интерфейса.
class _Glossary extends StatefulWidget {
  const _Glossary();

  @override
  State<_Glossary> createState() => _GlossaryState();
}

class _GlossaryState extends State<_Glossary> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    final l = context.l10n;
    final lang = context.lang;
    final q = _query.trim().toLowerCase();
    final terms = [
      for (final g in kGlossary)
        if (q.isEmpty ||
            g.term.get(lang).toLowerCase().contains(q) ||
            (g.aka?.get(lang).toLowerCase().contains(q) ?? false) ||
            g.definition.get(lang).toLowerCase().contains(q))
          g,
    ]..sort((a, b) => a.term.get(lang).toLowerCase().compareTo(b.term.get(lang).toLowerCase()));
    String? lastLetter;
    // Таблица записи ходов — первой, пока не ищут (или ищут «запись»).
    final notation = l.rulesNotationTitle.toLowerCase();
    final children = <Widget>[if (q.isEmpty || notation.contains(q)) const _NotationTable()];
    for (final g in terms) {
      final term = g.term.get(lang);
      final letter = term.characters.first.toUpperCase();
      if (letter != lastLetter && q.isEmpty) {
        lastLetter = letter;
        children.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 12, 0, 4),
            child: Text(letter, style: display(15, color: t.accentText)),
          ),
        );
      }
      children.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(term, style: body(16, weight: 800, color: t.text)),
                  if (g.scope != GlossaryScope.both)
                    _ScopeChip(g.scope == GlossaryScope.long ? l.rulesScopeLong : l.rulesScopeShort),
                ],
              ),
              if (g.aka != null)
                Text(
                  g.aka!.get(lang),
                  style: body(13, color: t.textMuted).copyWith(fontStyle: FontStyle.italic),
                ),
              const SizedBox(height: 3),
              Text(g.definition.get(lang), style: body(14.5, color: t.text).copyWith(height: 1.4)),
            ],
          ),
        ),
      );
    }
    return ReadableWidth(
      maxWidth: 760,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: l.rulesSearch,
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: t.surface,
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              ),
            ),
          ),
          Expanded(
            child: terms.isEmpty
                ? Center(
                    child: Text(l.rulesNothingFound, style: body(15, color: t.textMuted)),
                  )
                : ListView(
                    padding: EdgeInsets.fromLTRB(20, 4, 20, DuoLayout.scrollEnd(context, 32)),
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    children: children,
                  ),
          ),
        ],
      ),
    );
  }
}

/// «Запись ходов»: буквы фигур и знаки, как они видны в списке ходов.
class _NotationTable extends StatelessWidget {
  const _NotationTable();

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    final l = context.l10n;
    final lang = context.lang;
    Widget row(NotationRow r) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 64,
            child: Text(r.sign.get(lang), style: body(16, weight: 800, color: t.accentText)),
          ),
          Expanded(
            child: Text(r.meaning.get(lang), style: body(14.5, color: t.text)),
          ),
          if (r.example != null) Text(r.example!.get(lang), style: body(14, weight: 600, color: t.textMuted)),
        ],
      ),
    );
    return Container(
      margin: const EdgeInsets.only(top: 10, bottom: 18),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(color: t.surface, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l.rulesNotationTitle, style: body(17, weight: 800, color: t.text)),
          const SizedBox(height: 4),
          Text(l.rulesNotationIntro, style: body(13.5, color: t.textMuted).copyWith(height: 1.35)),
          const SizedBox(height: 10),
          for (final r in kNotationPieces) row(r),
          Divider(color: t.textMuted.withValues(alpha: 0.25), height: 18),
          for (final r in kNotationSigns) row(r),
          const SizedBox(height: 10),
          Text(kNotationExample.get(lang), style: body(14.5, weight: 700, color: t.text)),
        ],
      ),
    );
  }
}

class _ScopeChip extends StatelessWidget {
  const _ScopeChip(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: t.accentText.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(8)),
      child: Text(text, style: body(11.5, weight: 700, color: t.accentText)),
    );
  }
}
