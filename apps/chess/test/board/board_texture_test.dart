import 'dart:io' as io;

import 'package:chess/features/board/board_theme.dart';
import 'package:flutter_test/flutter_test.dart';

/// Текстурные доски: картинка на месте и объявлена в pubspec.
void main() {
  test('у текстурных тем есть картинка доски', () {
    final pubspec = io.File('pubspec.yaml').readAsStringSync();
    var textured = 0;
    for (final id in kBundledThemeIds) {
      final t = BoardTheme.tryParse(io.File('assets/themes/$id.json').readAsStringSync())!;
      final tex = t.texture;
      if (tex == null) continue;
      textured++;
      expect(io.File(tex).existsSync(), isTrue, reason: tex);
      expect(pubspec, contains('- ${tex.substring(0, tex.lastIndexOf('/') + 1)}'), reason: tex);
    }
    expect(textured, 11);
  });
}
