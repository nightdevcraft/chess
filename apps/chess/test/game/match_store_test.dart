import 'dart:convert';

import 'package:chess/core/storage/kv_store.dart';
import 'package:chess/features/game/match_controller.dart';
import 'package:chess/features/game/match_store.dart';
import 'package:chess/features/settings/game_settings.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('годное сохранение читается, битое — стирается и не даёт «Продолжить»', () async {
    final kv = MemoryKvStore();
    var changes = 0;
    final store = KvMatchStore(kv, key: 'm', onChanged: () => changes++);

    final c = MatchController.fromPosition(
      fen: kInitialFEN,
      level: BotLevel.novice,
    );
    await store.save(c.toJson());
    expect(store.load(), isNotNull);
    c.dispose();

    await kv.put('m', '{"v":1,"level":"novice","game":{"мусор":true}}');
    expect(store.load(), isNull);
    await Future<void>.delayed(Duration.zero);
    expect(kv.contains('m'), isFalse, reason: 'битое сохранение стёрто');

    await kv.put('m', 'не json');
    expect(store.load(), isNull);
    expect(changes, greaterThan(0));
  });

  test('сохранение из более новой версии не читается', () {
    final c = MatchController.fromPosition(
      fen: kInitialFEN,
      level: BotLevel.novice,
    );
    final json = c.toJson()..['v'] = kMatchSaveVersion + 1;
    expect(MatchController.resume(jsonDecode(jsonEncode(json)) as Map<String, Object?>), isNull);
    c.dispose();
  });

  test('настройки: испорченное поле не сбрасывает остальные', () {
    final s = GameSettings.fromJson({
      'level': 'master',
      'themeId': 'marble',
      'autoConfirm': 'да',
      'side': 42,
      'speed': 1.5,
    });
    expect(s.level, BotLevel.master);
    expect(s.themeId, 'marble');
    expect(s.speed, 1.5);
    expect(s.autoConfirm, const GameSettings().autoConfirm);
    expect(s.sideChoice, const GameSettings().sideChoice);
  });
}
