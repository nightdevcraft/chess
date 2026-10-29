import 'package:chess/features/tutorial/lessons.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('у уроков разные id, в каждом есть шаги', () {
    expect(kLessons.map((l) => l.id).toSet(), hasLength(kLessons.length));
    for (final l in kLessons) {
      expect(l.steps, isNotEmpty, reason: l.id);
    }
  });

  for (final l in kLessons) {
    for (final (i, s) in l.steps.indexed) {
      test('${l.id} #${i + 1}: позиция читается${s is Task ? ', цель достижима и не любая' : ''}', () {
        final g = s.game;
        if (s is Explain) {
          if (s.movesFrom != null) {
            expect(g.targetsFrom(Square.fromName(s.movesFrom!)), isNotEmpty);
          }
          return;
        }
        final t = s as Task;
        expect(g.isOver, isFalse);
        final moves = g.allMoves();
        final ok = [for (final m in moves) if (t.accepts(g.play(m), m)) m];
        expect(ok, isNotEmpty, reason: 'нет хода, выполняющего цель');
        if (moves.length > 1 && t.goal != null) {
          expect(ok.length, lessThan(moves.length), reason: 'цель выполняет любой ход');
        }
      });
    }
  }
}
