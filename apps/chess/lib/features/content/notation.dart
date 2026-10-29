import 'package:chess/l10n/l10n.dart';

/// Запись хода на языке интерфейса. Движок пишет по-английски (SAN: `Nf3`,
/// `Bxc4`, `O-O`, `e8=Q+`); по-русски — как в книгах: `Кf3`, `С:c4`,
/// `0-0`, `e8=Ф+`. Поля (`f3`) остаются латиницей — так и в русской записи.
String localSan(String san, String lang) {
  if (lang != 'ru') return san;
  if (san.startsWith('O-O')) return san.replaceAll('O', '0');
  final out = StringBuffer();
  for (final ch in san.split('')) {
    out.write(switch (ch) {
      'K' => 'Кр',
      'Q' => 'Ф',
      'R' => 'Л',
      'B' => 'С',
      'N' => 'К',
      'x' => ':',
      _ => ch,
    });
  }
  return out.toString();
}

/// Строка таблицы «Запись ходов» в словаре: знак и что он значит.
final class NotationRow {
  const NotationRow(this.sign, this.meaning, [this.example]);

  final Tr sign;
  final Tr meaning;
  final Tr? example;
}

const List<NotationRow> kNotationPieces = [
  NotationRow(Tr('Кр', 'K'), Tr('король', 'king'), Tr('Крe2', 'Ke2')),
  NotationRow(Tr('Ф', 'Q'), Tr('ферзь', 'queen'), Tr('Фh5', 'Qh5')),
  NotationRow(Tr('Л', 'R'), Tr('ладья', 'rook'), Tr('Лd1', 'Rd1')),
  NotationRow(Tr('С', 'B'), Tr('слон', 'bishop'), Tr('Сc4', 'Bc4')),
  NotationRow(Tr('К', 'N'), Tr('конь', 'knight'), Tr('Кf3', 'Nf3')),
  NotationRow(Tr('—', '—'), Tr('пешка: буквы нет, только поле', 'pawn: no letter, just the square'), Tr('e4', 'e4')),
];

const List<NotationRow> kNotationSigns = [
  NotationRow(Tr(':', 'x'), Tr('взятие', 'capture'), Tr('С:c4, e4:d5', 'Bxc4, exd5')),
  NotationRow(Tr('+', '+'), Tr('шах', 'check'), Tr('Фh5+', 'Qh5+')),
  NotationRow(Tr('#', '#'), Tr('мат', 'checkmate'), Tr('Ф:f7#', 'Qxf7#')),
  NotationRow(Tr('0-0', 'O-O'), Tr('короткая рокировка', 'castling kingside'), null),
  NotationRow(Tr('0-0-0', 'O-O-O'), Tr('длинная рокировка', 'castling queenside'), null),
  NotationRow(Tr('=Ф', '=Q'), Tr('превращение пешки', 'pawn promotion'), Tr('e8=Ф', 'e8=Q')),
];

/// Пример: начало партии — номер хода, ход белых, ход чёрных.
const Tr kNotationExample = Tr('1. e4 e5  2. Кf3 Кc6  3. Сb5 a6', '1. e4 e5  2. Nf3 Nc6  3. Bb5 a6');
