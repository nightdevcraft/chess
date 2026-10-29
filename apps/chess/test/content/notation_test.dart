import 'package:chess/features/content/notation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('русская запись ходов', () {
    expect(localSan('Nf3', 'ru'), 'Кf3');
    expect(localSan('Bxc4', 'ru'), 'С:c4');
    expect(localSan('exd5', 'ru'), 'e:d5');
    expect(localSan('Kxe2+', 'ru'), 'Кр:e2+');
    expect(localSan('Qxf7#', 'ru'), 'Ф:f7#');
    expect(localSan('Rad1', 'ru'), 'Лad1', reason: 'вертикаль-уточнение — латиница');
    expect(localSan('e8=Q+', 'ru'), 'e8=Ф+');
    expect(localSan('O-O', 'ru'), '0-0');
    expect(localSan('O-O-O+', 'ru'), '0-0-0+');
  });

  test('английская запись не меняется', () {
    expect(localSan('Bxc4', 'en'), 'Bxc4');
    expect(localSan('O-O', 'en'), 'O-O');
  });
}
