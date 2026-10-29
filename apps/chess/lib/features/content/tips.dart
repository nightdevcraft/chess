import 'package:chess/l10n/l10n.dart';

/// Советы по шахматам — на экране ожидания, в меню и после партии.
const List<Tr> kTips = [
  Tr(
    'В начале партии займите центр пешками: e4, d4 для белых, e5, d5 для чёрных. Фигурам из центра проще дотянуться до любой части доски.',
    'Start by taking the centre with pawns: e4 and d4 for White, e5 and d5 for Black. Pieces in the centre reach every part of the board.',
  ),
  Tr(
    'Выводите коней и слонов раньше ферзя. Ранний ферзь становится мишенью, и соперник гоняет его с темпом.',
    'Bring out knights and bishops before the queen. An early queen becomes a target and your opponent chases it while developing.',
  ),
  Tr(
    'Рокируйтесь пораньше: король уходит из центра, а ладья выходит в игру.',
    'Castle early: the king leaves the centre and the rook joins the game.',
  ),
  Tr(
    'Перед каждым ходом спросите себя: что соперник хочет сделать своим последним ходом?',
    'Before every move, ask yourself what your opponent wants with their last move.',
  ),
  Tr(
    'Шахи, взятия, угрозы — проверяйте их первыми, и свои, и соперника.',
    'Checks, captures, threats: look at those first, both yours and your opponent’s.',
  ),
  Tr(
    'Не ходите одной фигурой дважды в дебюте без нужды: каждый ход — это время на развитие.',
    'Don’t move the same piece twice in the opening without a reason: every move is time for development.',
  ),
  Tr(
    'Ценность фигур: пешка — 1, конь и слон — 3, ладья — 5, ферзь — 9. Меняйтесь, когда это выгодно по счёту.',
    'Piece values: pawn 1, knight and bishop 3, rook 5, queen 9. Trade when the count is in your favour.',
  ),
  Tr(
    'Вилка — ход, которым фигура нападает сразу на две. Особенно опасны вилки конём.',
    'A fork attacks two pieces at once. Knight forks are the most dangerous.',
  ),
  Tr(
    'Связка: фигура не может уйти, потому что за ней стоит более ценная. Связанную фигуру выгодно атаковать ещё раз.',
    'A pin: a piece can’t move because a more valuable one stands behind it. Attack a pinned piece again.',
  ),
  Tr(
    'Ладьи сильнее всего на открытых вертикалях, где нет пешек.',
    'Rooks are strongest on open files with no pawns.',
  ),
  Tr(
    'Две ладьи на предпоследней горизонтали соперника часто решают партию.',
    'Two rooks on your opponent’s second rank often decide the game.',
  ),
  Tr(
    'В эндшпиле король — сильная фигура. Ведите его в центр.',
    'In the endgame the king is a strong piece. Bring it to the centre.',
  ),
  Tr(
    'Проходная пешка — та, которую не остановить пешкам соперника. Толкайте её вперёд.',
    'A passed pawn has no enemy pawns in its way. Push it.',
  ),
  Tr(
    'Если у соперника остался только король, не торопитесь: при одном неосторожном ходе мат превращается в пат и ничью.',
    'When your opponent has only a king left, take your time: one careless move turns mate into stalemate and a draw.',
  ),
  Tr(
    'Мат на последней горизонтали: король за своими пешками без «форточки» беззащитен перед ладьёй. Сделайте ход пешкой у короля заранее.',
    'Back-rank mate: a king behind its own pawns without an escape square falls to a rook. Make luft in advance.',
  ),
  Tr(
    'Не берите каждую фигуру, которую отдают. Сначала проверьте, нет ли ловушки.',
    'Don’t grab every piece that’s offered. Check for a trap first.',
  ),
];

/// Советы. Параметр — наследие Нард (длинные и короткие): у шахмат один
/// набор.
List<Tr> tipsFor({bool short = false}) => kTips;

/// Часы совета дня. Тесты ставят свои, чтобы эталоны не зависели от даты.
DateTime Function() tipClock = DateTime.now;

/// Совет дня.
Tr tipOfDay({bool short = false}) {
  final tips = tipsFor();
  return tips[tipClock().day % tips.length];
}
