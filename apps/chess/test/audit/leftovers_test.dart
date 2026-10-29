import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Слова из Нард, которым не место в текстах шахмат.
final _nardy = RegExp(r'фишк|нард|кубик|пипс|марс|дубл|Nardy|backgammon|checker|\bdice\b|\bpips?\b|doubles', caseSensitive: false);

void main() {
  for (final lang in ['ru', 'en']) {
    test('$lang: в строках интерфейса нет слов из Нард', () {
      final arb = jsonDecode(File('lib/l10n/app_$lang.arb').readAsStringSync()) as Map<String, Object?>;
      final hits = [
        for (final MapEntry(:key, :value) in arb.entries)
          // Реклама самих Нард (…Nardy…) — законное исключение.
          if (!key.startsWith('@') && !key.contains('Nardy') && value is String && _nardy.hasMatch(value))
            '$key: $value',
      ];
      expect(hits, isEmpty);
    });
  }
}
