import 'package:chess/l10n/l10n.dart';
import 'package:chess_engine/chess_engine.dart';

/// Шаг урока: объяснение («Далее») или задание на доске.
sealed class LessonStep {
  const LessonStep(this.text, {this.fen});

  final Tr text;

  /// Позиция; `null` — начальная.
  final String? fen;

  ChessGame get game => fen == null ? ChessGame.initial() : ChessGame.fromFen(fen!);
}

/// Объяснение. Доска всегда белыми снизу; подсвечены клетки [highlight],
/// а у фигуры на [movesFrom] — все её ходы.
final class Explain extends LessonStep {
  const Explain(super.text, {super.fen, this.highlight = const [], this.movesFrom});

  final List<String> highlight;
  final String? movesFrom;
}

/// Цель задания: позиция после хода и сам ход.
typedef TaskGoal = bool Function(ChessGame after, NormalMove move);

/// Задание: сделать ход из позиции [fen] так, чтобы выполнилась [goal].
/// Играет та сторона, чей ход в позиции.
final class Task extends LessonStep {
  const Task(
    super.text, {
    required String super.fen,
    this.goal,
    this.success = const Tr('Верно!', 'Correct!'),
    this.retry = const Tr('Не совсем. Попробуйте ещё раз.', 'Not quite. Try again.'),
    this.hint,
  });

  /// `null` — подходит любой допустимый ход.
  final TaskGoal? goal;
  final Tr success;
  final Tr retry;
  final Tr? hint;

  bool accepts(ChessGame after, NormalMove move) => goal?.call(after, move) ?? true;
}

final class Lesson {
  const Lesson(this.id, this.title, this.subtitle, this.steps);

  final String id;
  final Tr title;
  final Tr subtitle;
  final List<LessonStep> steps;
}

/// Курс готов: меню зовёт новичков в обучение.
bool get kCourseReady => true;

TaskGoal _to(String square, {String? from}) =>
    (after, m) => m.to == Square.fromName(square) && (from == null || m.from == Square.fromName(from));

bool _mate(ChessGame after, NormalMove m) => after.result?.end == GameEnd.checkmate;

const _mateRetry = Tr(
  'Это не мат: у короля соперника остался ход или фигура, которая закроет его. Попробуйте ещё раз.',
  'Not mate: the enemy king still has a move, or a piece can block. Try again.',
);

/// Курс обучения: от доски до первого мата. Каждое задание проверено тестом
/// (`test/tutorial/lessons_test.dart`): у позиции есть ход, выполняющий цель,
/// и ход, который её не выполняет (если ходов больше одного).
final List<Lesson> kLessons = [
  Lesson('board', const Tr('Доска', 'The board'), const Tr('Клетки, вертикали и горизонтали', 'Squares, files and ranks'), [
    const Explain(
      Tr(
        'Шахматная доска — 8 на 8, всего 64 клетки, светлые и тёмные по очереди. Доску кладут так, чтобы справа внизу у белых была светлая клетка.',
        'The board is 8 by 8: 64 squares, light and dark in turn. It is placed so that White has a light square in the bottom right corner.',
      ),
      highlight: ['h1'],
    ),
    const Explain(
      Tr(
        'Столбцы называют вертикалями и обозначают буквами a–h, строки — горизонталями, цифрами 1–8. У каждой клетки своё имя: подсвечена клетка e4.',
        'Columns are files, marked a–h; rows are ranks, marked 1–8. Every square has a name: the highlighted one is e4.',
      ),
      highlight: ['e4'],
    ),
    const Explain(
      Tr(
        'У каждой стороны 16 фигур: король, ферзь, две ладьи, два слона, два коня и восемь пешек. Белые всегда ходят первыми, дальше — по очереди.',
        'Each side has 16 pieces: a king, a queen, two rooks, two bishops, two knights and eight pawns. White always moves first, then the players take turns.',
      ),
      highlight: ['e1', 'e8'],
    ),
    const Task(
      Tr(
        'Сделайте первый ход: пешкой с e2 на e4. Нажмите на пешку, потом на клетку.',
        'Make the first move: pawn from e2 to e4. Tap the pawn, then the square.',
      ),
      fen: kInitialFEN,
      goal: _e2e4,
    ),
  ]),
  Lesson('rook', const Tr('Ладья', 'The rook'), const Tr('Ходит по прямой', 'Moves in straight lines'), [
    const Explain(
      Tr(
        'Ладья ходит по вертикали и горизонтали на любое число клеток, пока путь свободен. Перепрыгивать фигуры она не умеет.',
        'The rook moves along files and ranks any number of squares while the way is clear. It cannot jump over pieces.',
      ),
      fen: '4k3/8/8/8/3R4/8/8/4K3 w - - 0 1',
      movesFrom: 'd4',
    ),
    const Explain(
      Tr(
        'Бьют, вставая на клетку фигуры соперника: та уходит с доски. Свои фигуры бить нельзя.',
        'You capture by moving onto an enemy piece: it leaves the board. You can’t capture your own pieces.',
      ),
      fen: '4k3/8/8/3n4/8/8/3R4/4K3 w - - 0 1',
      highlight: ['d5'],
    ),
    Task(
      const Tr('Возьмите ладьёй чёрного коня.', 'Capture the black knight with the rook.'),
      fen: '4k3/8/8/3n4/8/8/3R4/4K3 w - - 0 1',
      goal: _to('d5'),
    ),
    Task(
      const Tr('А теперь — слона в углу.', 'Now the bishop in the corner.'),
      fen: '4k3/8/8/8/8/8/4K3/R6b w - - 0 1',
      goal: _to('h1'),
      hint: const Tr('Ладья пройдёт по всей первой горизонтали.', 'The rook can travel along the whole first rank.'),
    ),
  ]),
  Lesson('bishop', const Tr('Слон', 'The bishop'), const Tr('Ходит по диагонали', 'Moves diagonally'), [
    const Explain(
      Tr(
        'Слон ходит по диагонали на любое число клеток. Поэтому он всю партию остаётся на клетках одного цвета: у каждой стороны один светлопольный и один тёмнопольный слон.',
        'The bishop moves diagonally any number of squares, so it stays on one colour all game: each side has a light-squared and a dark-squared bishop.',
      ),
      fen: '4k3/7p/8/8/3B4/8/P7/4K3 w - - 0 1',
      movesFrom: 'd4',
    ),
    Task(
      const Tr('Возьмите слоном ладью.', 'Capture the rook with the bishop.'),
      fen: '4k2r/8/8/8/8/2B5/8/4K3 w - - 0 1',
      goal: _to('h8'),
      hint: const Tr('Длинная диагональ ведёт из угла в угол.', 'The long diagonal runs corner to corner.'),
    ),
  ]),
  Lesson('queen', const Tr('Ферзь', 'The queen'), const Tr('Ладья и слон в одной фигуре', 'A rook and a bishop in one'), [
    const Explain(
      Tr(
        'Ферзь ходит и как ладья, и как слон: по прямым и по диагоналям. Это самая сильная фигура — берегите её.',
        'The queen moves like a rook and a bishop together: along lines and diagonals. It is the strongest piece, so look after it.',
      ),
      fen: '4k3/8/8/8/3Q4/8/8/4K3 w - - 0 1',
      movesFrom: 'd4',
    ),
    Task(
      const Tr('Возьмите ферзём ладью.', 'Capture the rook with the queen.'),
      fen: '4k3/8/8/8/r7/8/8/3QK3 w - - 0 1',
      goal: _to('a4'),
    ),
  ]),
  Lesson(
    'king',
    const Tr('Король', 'The king'),
    const Tr('На одну клетку в любую сторону', 'One square in any direction'),
    [
      const Explain(
        Tr(
          'Король ходит на одну клетку в любую сторону. Вставать на клетку, которую бьёт соперник, ему нельзя: игра просто не даст так сходить.',
          'The king moves one square in any direction. It may not step onto a square the opponent attacks: the game won’t allow it.',
        ),
        fen: '7k/7p/8/8/4K3/8/P7/8 w - - 0 1',
        movesFrom: 'e4',
      ),
      Task(
        const Tr('Король тоже бьёт. Возьмите пешку.', 'The king captures too. Take the pawn.'),
        fen: '7k/8/8/4p3/4K3/8/8/8 w - - 0 1',
        goal: _to('e5'),
      ),
    ],
  ),
  Lesson(
    'knight',
    const Tr('Конь', 'The knight'),
    const Tr('Буквой «Г» и через фигуры', 'An L-shape, jumping over pieces'),
    [
      const Explain(
        Tr(
          'Конь ходит буквой «Г»: две клетки прямо и одну вбок. Только он перепрыгивает через фигуры.',
          'The knight moves in an L: two squares straight and one to the side. It is the only piece that jumps over others.',
        ),
        fen: '4k3/7p/8/8/3N4/8/P7/4K3 w - - 0 1',
        movesFrom: 'd4',
      ),
      Task(
        const Tr(
          'Вилка: найдите ход конём, после которого он нападает сразу на короля и ладью.',
          'A fork: find a knight move that attacks the king and the rook at once.',
        ),
        fen: 'r3k3/8/8/1N6/8/8/8/4K3 w - - 0 1',
        goal: _to('c7'),
        success: const Tr(
          'Вилка! Король должен уйти, и следующим ходом конь возьмёт ладью.',
          'A fork! The king must move, and next the knight takes the rook.',
        ),
        hint: const Tr(
          'Посмотрите на клетку между ними, на седьмой горизонтали.',
          'Look at the seventh rank, between them.',
        ),
      ),
    ],
  ),
  Lesson(
    'pawn',
    const Tr('Пешка', 'The pawn'),
    const Tr('Вперёд, бьёт наискосок, становится фигурой', 'Forward, captures diagonally, promotes'),
    [
      const Explain(
        Tr(
          'Пешка ходит только вперёд на одну клетку, а первым ходом — можно на две. Назад пешки не ходят.',
          'A pawn moves straight forward one square, or two on its first move. Pawns never move back.',
        ),
        fen: '4k3/8/8/8/8/8/4P3/4K3 w - - 0 1',
        movesFrom: 'e2',
      ),
      Task(
        const Tr(
          'Бьёт пешка не так, как ходит: на одну клетку вперёд наискосок. Возьмите коня.',
          'A pawn captures differently from how it moves: one square diagonally forward. Take the knight.',
        ),
        fen: '4k3/8/8/8/3n1p2/4P3/8/4K3 w - - 0 1',
        goal: _to('d4'),
        hint: const Tr('Конь дороже пешки.', 'A knight is worth more than a pawn.'),
      ),
      Task(
        const Tr(
          'Дойдя до последней горизонтали, пешка превращается в любую фигуру, кроме короля. Обычно выбирают ферзя. Проведите пешку.',
          'On reaching the last rank, a pawn becomes any piece except a king. Usually it’s a queen. Promote the pawn.',
        ),
        fen: '4k3/1P6/8/8/8/8/8/4K3 w - - 0 1',
        goal: _promotes,
      ),
    ],
  ),
  Lesson('check', const Tr('Шах и мат', 'Check and mate'), const Tr('Цель партии', 'The goal of the game'), [
    const Explain(
      Tr(
        'Шах — нападение на короля. На шах обязательно отвечают: уводят короля, закрываются или берут фигуру, которая шахует.',
        'Check is an attack on the king. You must answer it: move the king, block, or capture the checking piece.',
      ),
      fen: '4k3/8/8/8/8/8/8/4R1K1 b - - 0 1',
      highlight: ['e8', 'e1'],
    ),
    const Task(
      Tr('Ваш король под шахом. Уведите его из-под удара.', 'Your king is in check. Move it out of danger.'),
      fen: '4k3/8/8/8/8/8/8/4K2r w - - 0 1',
      success: Tr(
        'Верно! Вдоль первой горизонтали ладья больше не достаёт.',
        'Right! The rook no longer reaches along the first rank.',
      ),
    ),
    const Explain(
      Tr(
        'Мат — шах, от которого не уйти. Матом партия заканчивается: кто поставил мат, тот победил. Здесь черному королю мешают его же пешки.',
        'Mate is a check with no escape. Mate ends the game: whoever mates wins. Here the black king is boxed in by its own pawns.',
      ),
      fen: 'R5k1/5ppp/8/8/8/8/8/6K1 b - - 1 1',
      highlight: ['a8', 'g8'],
    ),
    const Task(
      Tr('Поставьте мат в один ход.', 'Checkmate in one move.'),
      fen: '6k1/5ppp/8/8/8/8/8/R5K1 w - - 0 1',
      goal: _mate,
      retry: _mateRetry,
      hint: Tr('Пешки не выпускают короля с последней горизонтали.', 'The pawns keep the king on the back rank.'),
    ),
    const Task(
      Tr('Ещё один мат: ферзь и король вместе.', 'Another mate: queen and king together.'),
      fen: 'k7/8/1K6/8/8/8/7Q/8 w - - 0 1',
      goal: _mate,
      retry: _mateRetry,
      hint: Tr('Ваш король уже держит седьмую горизонталь.', 'Your king already covers the seventh rank.'),
    ),
  ]),
  Lesson(
    'special',
    const Tr('Особые ходы', 'Special moves'),
    const Tr('Рокировка и взятие на проходе', 'Castling and en passant'),
    [
      const Explain(
        Tr(
          'Рокировка — ход королём на две клетки к ладье, ладья перепрыгивает через короля. Так король прячется, а ладья выходит в игру. Можно, если король и ладья ещё не ходили, между ними пусто, а король не под шахом и не проходит через битое поле.',
          'Castling: the king moves two squares toward a rook, and the rook jumps over it. The king hides and the rook joins the game. Allowed if neither has moved, the squares between are empty, and the king is not in check and doesn’t cross an attacked square.',
        ),
        fen: 'r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1',
        highlight: ['g1', 'c1'],
      ),
      Task(
        const Tr('Сделайте короткую рокировку: король — на g1.', 'Castle kingside: king to g1.'),
        fen: 'r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1',
        goal: _to('g1', from: 'e1'),
      ),
      const Explain(
        Tr(
          'Взятие на проходе: если пешка соперника прыгнула на две клетки и встала рядом с вашей, её можно взять так, будто она сходила на одну. Только сразу, следующим ходом.',
          'En passant: if an enemy pawn jumps two squares and lands next to yours, you may capture it as if it moved one. Only immediately, on the very next move.',
        ),
        fen: 'rnbqkbnr/ppp1p1pp/8/3pPp2/8/8/PPPP1PPP/RNBQKBNR w KQkq f6 0 3',
        highlight: ['f5', 'f6'],
      ),
      Task(
        const Tr(
          'Чёрная пешка только что прыгнула f7–f5. Возьмите её на проходе.',
          'The black pawn just jumped f7–f5. Capture it en passant.',
        ),
        fen: 'rnbqkbnr/ppp1p1pp/8/3pPp2/8/8/PPPP1PPP/RNBQKBNR w KQkq f6 0 3',
        goal: _to('f6', from: 'e5'),
        hint: const Tr(
          'Пешка e5 встаёт на f6, а снимается пешка f5.',
          'The e5 pawn goes to f6, and the f5 pawn is removed.',
        ),
      ),
    ],
  ),
  Lesson('draw', const Tr('Ничья', 'Draws'), const Tr('Пат, повторение, 50 ходов', 'Stalemate, repetition, fifty moves'), [
    const Explain(
      Tr(
        'Пат: ходить нечем, но шаха нет. Это ничья, даже если у соперника гора фигур. Здесь ход чёрных — королю некуда ступить.',
        'Stalemate: no legal moves but no check. It’s a draw, even if the opponent has many pieces. Here Black to move — the king has nowhere to go.',
      ),
      fen: 'k7/8/1Q6/8/8/8/8/7K b - - 0 1',
      highlight: ['a8'],
    ),
    const Task(
      Tr(
        'Поставьте мат — но осторожно, один ход ферзём даёт пат.',
        'Deliver mate — but careful, one queen move is stalemate.',
      ),
      fen: 'k7/8/1K6/8/8/8/8/2Q5 w - - 0 1',
      goal: _mate,
      retry: Tr(
        'Не мат. Если у чёрных нет ходов и нет шаха — это пат и ничья. Ещё раз.',
        'Not mate. If Black has no moves and no check, it’s stalemate — a draw. Try again.',
      ),
      hint: Tr('Шах должен быть по восьмой горизонтали.', 'The check must come along the eighth rank.'),
    ),
    const Explain(
      Tr(
        'Ещё ничья: позиция повторилась три раза; за 50 ходов никто ничего не взял и не сходил пешкой; на доске не хватает фигур для мата (например, король против короля). Ничью можно и просто согласовать.',
        'More draws: the same position three times; 50 moves with no capture and no pawn move; not enough material to mate (say, king against king). Players can also simply agree to a draw.',
      ),
    ),
  ]),
];

bool _e2e4(ChessGame after, NormalMove m) => m.from == Square.fromName('e2') && m.to == Square.fromName('e4');

bool _promotes(ChessGame after, NormalMove m) => m.promotion != null;
