import 'package:chess/app/orientation_policy.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../golden/foldables.dart';

void main() {
  group('закреплять ли портрет', () {
    // Портрет — только где в альбомной ряд доски меньше 44.
    for (final (name, size, padding, lock) in const [
      ('iPhone 17', Size(402, 874), EdgeInsets.only(top: 62, bottom: 34), true),
      ('iPhone SE', Size(375, 667), EdgeInsets.only(top: 20), true),
      ('Android-телефон', Size(412, 915), EdgeInsets.only(top: 24, bottom: 24), true),
      ('iPad', Size(820, 1180), EdgeInsets.only(top: 24, bottom: 20), false),
      ('iPad в альбомной', Size(1180, 820), EdgeInsets.only(top: 24, bottom: 20), false),
    ]) {
      test(name, () => expect(locksPortrait(size, padding), lock));
    }
    for (final (w, lock) in [
      (kDuoOuter, true),
      (kDuoOuterLandscape, true),
      (kDuoInnerPortrait, false),
      (kDuoInnerLandscape, false),
      (kFold76Outer, true),
      (kFold76Inner, false),
      (kPixelFoldOuter, true),
      (kPixelFoldInner, false),
    ]) {
      test('$w', () => expect(locksPortrait(w.size, w.padding), lock));
    }
  });

  test('сложить и раскрыть: ориентация закрепляется и освобождается, без качелей', () async {
    final calls = <List<DeviceOrientation>>[];
    final policy = OrientationPolicy(apply: (o) async => calls.add(o));
    await policy.update(kDuoOuter.size, kDuoOuter.padding);
    expect(calls, [
      [DeviceOrientation.portraitUp],
    ]);
    // Раскрыли — внутренний экран не закрепляется.
    await policy.update(kDuoInnerPortrait.size, kDuoInnerPortrait.padding);
    expect(calls.last, isEmpty);
    // Повернули внутренний — решение то же, повторного вызова нет.
    await policy.update(kDuoInnerLandscape.size, kDuoInnerLandscape.padding);
    expect(calls, hasLength(2));
    // Сложили обратно.
    await policy.update(kDuoOuter.size, kDuoOuter.padding);
    expect(calls.last, [DeviceOrientation.portraitUp]);
    expect(calls, hasLength(3));
  });

  test('решение на экран принимается один раз', () async {
    final calls = <List<DeviceOrientation>>[];
    final policy = OrientationPolicy(apply: (o) async => calls.add(o));
    // Тот же экран в другой ориентации и с другой оценкой отступов не
    // переигрывает решение.
    await policy.update(const Size(900, 620), EdgeInsets.zero);
    final first = policy.locked;
    await policy.update(const Size(620, 900), const EdgeInsets.only(top: 200));
    expect(policy.locked, first);
    expect(calls, hasLength(1));
  });
}
