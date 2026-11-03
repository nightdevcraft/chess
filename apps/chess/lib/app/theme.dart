import 'package:chess/features/board/board_texture.dart';
import 'package:chess/features/board/board_theme.dart';
import 'package:chess/features/board/fx_sprites.dart';
import 'package:chess/features/board/piece_art.dart';
import 'package:chess/features/progress/progress_provider.dart';
import 'package:chess/features/progress/styles_catalog.dart';
import 'package:chess/features/settings/game_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Все темы доски: встроенные JSON плюс пришедшие удалённо. Загружаются в
/// `main` до первого кадра.
final themesProvider = Provider<Map<String, BoardTheme>>(
  (ref) => const {'night': BoardTheme.night},
);

/// Выбранная и открытая армия фигур — ключ ('classic', 'romans', …).
final selectedArmyProvider = Provider<String>((ref) {
  final piecesId = ref.watch(gameSettingsProvider.select((s) => s.piecesId));
  final owned = ref.watch(ownedItemsProvider);
  return collectionItem(owned.contains(piecesId) ? piecesId : kDefaultPieces)?.key ?? 'classic';
});

/// «Подсмотреть классику»: армия персонажей на время показана обычными
/// фигурами — если забыл, кто есть кто. Не сохраняется: после перезапуска
/// снова персонажи.
final class ClassicPeek extends Notifier<bool> {
  @override
  bool build() => false;

  void toggle() => state = !state;

  /// Снова персонажи: классика включается только внутри одной партии.
  /// Сброс приходит из dispose экрана — провайдер к этому времени может быть
  /// уже закрыт (выход из приложения, тесты).
  ///
  /// Уже выключено — состояние не трогаем: сброс зовётся из `initState`
  /// экрана партии, когда дерево ещё строится, и запись в провайдер там —
  /// ошибка Riverpod.
  void reset() {
    if (ref.mounted && state) state = false;
  }
}

final classicPeekProvider = NotifierProvider<ClassicPeek, bool>(ClassicPeek.new);

/// Текущая тема: выбранная в настройках доска, если открыта, иначе «Ночь»;
/// поверх — выбранные и открытые армия фигур, след хода и эффект победы.
/// Пока картинки армии грузятся (доли секунды), фигуры — классические.
final currentThemeProvider = Provider<BoardTheme>((ref) {
  final themes = ref.watch(themesProvider);
  final (themeId, trailId, winId) = ref.watch(
    gameSettingsProvider.select((s) => (s.themeId, s.trailId, s.winId)),
  );
  final owned = ref.watch(ownedItemsProvider);
  final fallback = themes['night'] ?? BoardTheme.night;
  final plain = owned.contains(themeId) ? (themes[themeId] ?? fallback) : fallback;
  final tex = plain.texture;
  final base = tex == null ? plain : plain.withTexture(ref.watch(boardTextureProvider(tex)).value);
  String pick(String id, String def) => owned.contains(id) ? id : def;
  final army = ref.watch(selectedArmyProvider);
  final peek = ref.watch(classicPeekProvider) && kBustArmyIds.contains(army);
  final trail = collectionItem(pick(trailId, kDefaultTrail))?.key ?? 'none';
  final win = collectionItem(pick(winId, kDefaultWin))?.key ?? 'fall';
  final armyArt = army == 'classic' ? null : ref.watch(armyArtProvider(army)).value;
  final fx = ref.watch(fxSpritesProvider).value;
  return base.withCosmetics(trail: trail, winFx: win, pieceArt: peek ? null : armyArt, fx: fx, battleArt: armyArt);
});

/// Один шрифт на всё — Onest, заголовки отличаются весом и размером.
/// Шрифт переменный: вес задаётся
/// осью `wght`, а не только `fontWeight`.
TextStyle display(double size, {int weight = 700, Color? color}) => TextStyle(
      fontFamily: 'Onest',
      fontSize: size,
      color: color,
      fontWeight: FontWeight.values[(weight ~/ 100 - 1).clamp(0, 8)],
      fontVariations: [FontVariation.weight(weight.toDouble())],
    );

/// Крупный заголовок: у тем наборов — их шрифт (`Forum`, `MarckScript`),
/// у остальных — как [display].
TextStyle headline(BoardTheme t, double size, {Color? color}) => switch (t.headFont) {
      null => display(size, color: color),
      final f => TextStyle(fontFamily: f, fontSize: size * (f == 'MarckScript' ? 1.3 : 1.15), height: 1.1, color: color),
    };

TextStyle body(double size, {int weight = 500, Color? color}) => TextStyle(
      fontFamily: 'Onest',
      fontSize: size,
      color: color,
      fontWeight: FontWeight.values[(weight ~/ 100 - 1).clamp(0, 8)],
      fontVariations: [FontVariation.weight(weight.toDouble())],
    );

/// Размеры интерфейса. «Крупный интерфейс»: кнопки 56–60, текст 15–17.
@immutable
final class UiScale {
  const UiScale({required this.large});

  final bool large;

  double get button => large ? 58 : 50;
  double get text => large ? 16.5 : 15;
  double get small => large ? 14.5 : 13;
  double get title => large ? 24 : 22;
  double get icon => large ? 28 : 24;
}

ThemeData buildAppTheme(BoardTheme t, {required bool large}) {
  final ui = UiScale(large: large);
  final scheme = ColorScheme.fromSeed(
    seedColor: t.accentText,
    brightness: t.dark ? Brightness.dark : Brightness.light,
  ).copyWith(
    primary: t.button,
    onPrimary: t.onButton,
    secondary: t.accent,
    surface: t.background,
    onSurface: t.text,
    surfaceContainerHighest: t.surface,
    surfaceContainer: t.surface,
    surfaceContainerLow: t.surface,
    onSurfaceVariant: t.textMuted,
  );
  final base = ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    fontFamily: 'Onest',
    scaffoldBackgroundColor: t.background,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: t.text,
      displayColor: t.text,
      fontFamily: 'Onest',
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: t.background,
      foregroundColor: t.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: display(ui.title - 4, color: t.text),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: t.button,
        foregroundColor: t.onButton,
        minimumSize: Size(64, ui.button),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(ui.button / 2.6)),
        textStyle: display(ui.text, weight: 700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: t.text,
        minimumSize: Size(64, ui.button),
        side: BorderSide(color: t.textMuted.withValues(alpha: 0.5)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(ui.button / 2.6)),
        textStyle: body(ui.text, weight: 700),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: t.accentText,
        minimumSize: const Size(44, 44),
        textStyle: body(ui.text, weight: 700),
      ),
    ),
    listTileTheme: ListTileThemeData(
      textColor: t.text,
      iconColor: t.textMuted,
      minVerticalPadding: large ? 14 : 10,
      titleTextStyle: body(ui.text, weight: 600, color: t.text),
      subtitleTextStyle: body(ui.small, color: t.textMuted),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? t.onButton : null,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? t.button : null,
      ),
    ),
    cardTheme: CardThemeData(
      color: t.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: t.surface,
      contentTextStyle: body(ui.text, color: t.text),
      behavior: SnackBarBehavior.floating,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: t.background,
      showDragHandle: true,
      // На планшете и десктопе лист — карточкой, а не во всю ширину.
      constraints: const BoxConstraints(maxWidth: 560),
    ),
    dialogTheme: DialogThemeData(backgroundColor: t.background),
    dividerTheme: DividerThemeData(color: t.textMuted.withValues(alpha: 0.18)),
  );
}
