import 'package:chess/l10n/l10n.dart';

/// Для какой разновидности термин. У шахмат одна — все термины общие;
/// разделение осталось от Нард (длинные и короткие).
enum GlossaryScope { both, long, short }

final class GlossaryTerm {
  const GlossaryTerm(this.term, this.definition, {this.scope = GlossaryScope.both, this.aka});

  final Tr term;
  final Tr definition;
  final GlossaryScope scope;

  /// Другие названия — для поиска и строкой под термином.
  final Tr? aka;
}

/// Словарь шахматных терминов. Порядок здесь не важен: экран сортирует по
/// алфавиту языка интерфейса.
const List<GlossaryTerm> kGlossary = [
  GlossaryTerm(
    Tr('Шах', 'Check'),
    Tr(
      'Нападение на короля. На шах нужно ответить сразу.',
      'An attack on the king. It must be answered at once.',
    ),
  ),
  GlossaryTerm(
    Tr('Мат', 'Checkmate'),
    Tr(
      'Шах, от которого нет защиты. Партия окончена.',
      'A check with no defence. The game is over.',
    ),
  ),
  GlossaryTerm(
    Tr('Пат', 'Stalemate'),
    Tr(
      'У игрока нет ни одного хода, но король не под шахом. Ничья.',
      'The player to move has no legal move but is not in check. A draw.',
    ),
  ),
  GlossaryTerm(
    Tr('Рокировка', 'Castling'),
    Tr(
      'Ход короля на две клетки к ладье с переносом ладьи через короля. Один раз за партию.',
      'The king moves two squares toward a rook and the rook jumps over it. Once per game.',
    ),
  ),
  GlossaryTerm(
    Tr('Взятие на проходе', 'En passant'),
    Tr(
      'Взятие пешки, которая прыгнула на две клетки мимо вашей пешки. Только сразу.',
      'Capturing a pawn that has just jumped two squares past yours. Only immediately.',
    ),
    aka: Tr('ан пассан', 'en passant'),
  ),
  GlossaryTerm(
    Tr('Превращение', 'Promotion'),
    Tr(
      'Пешка, дошедшая до последней горизонтали, становится любой фигурой, кроме короля.',
      'A pawn reaching the last rank becomes any piece except a king.',
    ),
  ),
  GlossaryTerm(
    Tr('Вилка', 'Fork'),
    Tr(
      'Нападение одной фигуры сразу на две фигуры соперника.',
      'One piece attacking two enemy pieces at once.',
    ),
  ),
  GlossaryTerm(
    Tr('Связка', 'Pin'),
    Tr(
      'Фигура не может уйти с линии, потому что за ней стоит более ценная фигура или король.',
      'A piece can\'t leave a line because a more valuable piece or the king stands behind it.',
    ),
  ),
  GlossaryTerm(
    Tr('Дебют', 'Opening'),
    Tr(
      'Начало партии: фигуры выходят на позиции, король уходит в безопасное место.',
      'The first phase: pieces develop and the king gets to safety.',
    ),
  ),
  GlossaryTerm(
    Tr('Миттельшпиль', 'Middlegame'),
    Tr(
      'Середина партии, когда фигуры развиты и идёт борьба.',
      'The middle phase, when pieces are developed and the fight is on.',
    ),
  ),
  GlossaryTerm(
    Tr('Эндшпиль', 'Endgame'),
    Tr(
      'Окончание партии, когда фигур на доске мало. Король становится сильной фигурой.',
      'The final phase with few pieces left. The king becomes a strong piece.',
    ),
  ),
  GlossaryTerm(
    Tr('Гамбит', 'Gambit'),
    Tr(
      'Дебют, в котором отдают пешку или фигуру ради быстрого развития или атаки.',
      'An opening that gives up material for quick development or attack.',
    ),
  ),
  GlossaryTerm(
    Tr('Размен', 'Exchange'),
    Tr(
      'Взаимное взятие фигур примерно равной ценности.',
      'Mutual capture of pieces of roughly equal value.',
    ),
  ),
  GlossaryTerm(
    Tr('Проходная пешка', 'Passed pawn'),
    Tr(
      'Пешка, путь которой не перекрывают пешки соперника — ни на своей, ни на соседних вертикалях.',
      'A pawn with no enemy pawns in front of it on its own or adjacent files.',
    ),
  ),
  GlossaryTerm(
    Tr('Вертикаль', 'File'),
    Tr(
      'Столбец доски, от a до h.',
      'A column of the board, from a to h.',
    ),
  ),
  GlossaryTerm(
    Tr('Горизонталь', 'Rank'),
    Tr(
      'Ряд доски, от 1 до 8.',
      'A row of the board, from 1 to 8.',
    ),
  ),
  GlossaryTerm(
    Tr('Темп', 'Tempo'),
    Tr(
      'Один ход. «Выиграть темп» — сделать полезный ход, заставив соперника потратить свой впустую.',
      'A single move. Gaining a tempo means making a useful move while your opponent wastes one.',
    ),
  ),
  GlossaryTerm(
    Tr('Цугцванг', 'Zugzwang'),
    Tr(
      'Положение, в котором любой ход ухудшает позицию, а пропустить ход нельзя.',
      'A position where every move makes things worse, and passing is not allowed.',
    ),
  ),
];
