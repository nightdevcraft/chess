import 'package:chess/features/game/engine_service.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// Stockfish из плагина поднимается внутри приложения и отвечает ходом.
/// Запуск: `flutter test integration_test/engine_test.dart -d macos`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Stockfish в приложении: ход каждого уровня и подсказка', (tester) async {
    await tester.runAsync(() async {
      final engine = EngineService();
      var g = ChessGame.initial();
      for (final level in BotLevel.values) {
        final sw = Stopwatch()..start();
        final m = await engine.choose(g, level).timeout(const Duration(seconds: 20));
        expect(engine.failed, isFalse, reason: 'движок не поднялся — ход запасной');
        expect(g.isLegal(m), isTrue);
        // ignore: avoid_print
        print('${level.name}: ${m.uci} за ${sw.elapsedMilliseconds} мс');
        g = g.play(m);
      }
      final h = await engine.hint(g);
      expect(h, isNotNull);
      expect(g.isLegal(h!), isTrue);
      // ignore: avoid_print
      print('подсказка: ${h.uci}');
    });
  });
}
