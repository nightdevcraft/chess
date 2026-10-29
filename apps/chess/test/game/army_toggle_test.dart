import 'package:chess/app/theme.dart';
import 'package:chess/core/storage/kv_store.dart';
import 'package:chess/features/board/board_theme.dart';
import 'package:chess/features/board/piece_art.dart';
import 'package:chess/features/progress/progress_provider.dart';
import 'package:chess/features/settings/game_settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// «Классические фигуры» на экране партии: армия персонажей на время
/// показывается обычными фигурами; у классических наборов не действует.
void main() {
  ProviderContainer make(String piecesId) {
    final c = ProviderContainer(overrides: [
      kvStoreProvider.overrideWithValue(MemoryKvStore()),
      themesProvider.overrideWithValue(const {'night': BoardTheme.night}),
      ownedItemsProvider.overrideWithValue({'pieces.classic', 'pieces.romans', 'pieces.staunton'}),
      for (final id in ['romans', 'staunton'])
        armyArtProvider(id).overrideWith((ref) async => PieceArt(id, const {})),
    ]);
    addTearDown(c.dispose);
    c.read(gameSettingsProvider.notifier).update((s) => s.copyWith(piecesId: piecesId));
    return c;
  }

  test('персонажи ↔ классика', () async {
    final c = make('pieces.romans');
    await c.read(armyArtProvider('romans').future);
    expect(c.read(selectedArmyProvider), 'romans');
    expect(c.read(currentThemeProvider).pieceArt?.id, 'romans');
    c.read(classicPeekProvider.notifier).toggle();
    expect(c.read(currentThemeProvider).pieceArt, isNull);
    expect(c.read(currentThemeProvider).battleArt?.id, 'romans', reason: 'бой — героями и при классике');
    c.read(classicPeekProvider.notifier).toggle();
    expect(c.read(currentThemeProvider).pieceArt?.id, 'romans');
  });

  test('классический набор переключатель не трогает', () async {
    final c = make('pieces.staunton');
    await c.read(armyArtProvider('staunton').future);
    c.read(classicPeekProvider.notifier).toggle();
    expect(c.read(currentThemeProvider).pieceArt?.id, 'staunton');
  });
}
