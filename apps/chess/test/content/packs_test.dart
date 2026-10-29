import 'package:chess/features/progress/progress.dart';
import 'package:chess/features/progress/styles_catalog.dart';
import 'package:chess/features/settings/game_settings.dart';
import 'package:flutter_test/flutter_test.dart';

/// Наборы оформления: открытие, ролики (iOS), применение и «изменён».
void main() {
  final rome = packById('pack.rome')!;

  test('набор открывает свою доску и армию', () {
    final (p, d) = const Progress().unlockStyle(rome.id);
    expect(p.owns('pack.rome'), isTrue);
    expect(p.owns('forum'), isTrue);
    expect(p.owns('pieces.romans'), isTrue);
    expect(p.owns('forest'), isFalse);
    expect(d.styles, containsAll(['pack.rome', 'forum', 'pieces.romans', 'sticker.r1_ave', 'sticker.r8_truce']));
    expect(p.owns('sticker.f1_bullseye'), isFalse, reason: 'стикеры другого набора');
  });

  test('армии и доски наборов не открываются условиями', () {
    var p = const Progress();
    p = p.syncUnlocks();
    for (final i in kCollection.where((i) => i.unlock == UnlockKind.pack || i.unlock == UnlockKind.store)) {
      expect(p.owns(i.id), isFalse, reason: i.id);
    }
  });

  test('число роликов — из удалённого конфига', () {
    expect(packAdsNeeded(const {}), kPackAds);
    expect(packAdsNeeded(const {'packAds': 4}), 4);
    expect(packAdsNeeded(const {'packAds': 0}), kPackAds, reason: 'мусор — по умолчанию');
    expect(packAdsNeeded(const {'packAds': '5'}), kPackAds);
    var p = const Progress();
    for (var i = 0; i < 3; i++) {
      (p, _) = p.watchPackAd(rome.id, need: 4);
    }
    expect(p.owns(rome.id), isFalse);
    (p, _) = p.watchPackAd(rome.id, need: 4);
    expect(p.owns(rome.id), isTrue);
  });

  test('ролики копятся и открывают набор на последнем', () {
    var p = const Progress();
    for (var i = 1; i < kPackAds; i++) {
      (p, _) = p.watchPackAd(rome.id);
      expect(p.owns(rome.id), isFalse);
    }
    expect(p.packAds[rome.id], kPackAds - 1);
    final again = Progress.fromJson(p.toJson());
    expect(again.packAds[rome.id], kPackAds - 1, reason: 'прогресс роликов сохраняется');
    (p, _) = again.watchPackAd(rome.id);
    expect(p.owns(rome.id), isTrue);
    expect(p.owns('pieces.romans'), isTrue);
  });

  test('выбор набора, «изменён» и «вернуть»', () {
    var s = const GameSettings().withPack(rome);
    expect(s.themeId, 'forum');
    expect(s.piecesId, 'pieces.romans');
    expect(s.hasPackIntact(rome), isTrue);
    s = s.copyWith(themeId: 'marble');
    expect(s.hasPackIntact(rome), isFalse);
    expect(s.packId, rome.id, reason: 'набор помнится — карточка покажет «изменён»');
    expect(s.piecesId, 'pieces.romans', reason: 'остальное остаётся');
    s = s.withPack(rome);
    expect(s.hasPackIntact(rome), isTrue);
    expect(GameSettings.fromJson(s.toJson()).packId, rome.id);
  });
}
