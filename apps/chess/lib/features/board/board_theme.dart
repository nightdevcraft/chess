import 'dart:convert';
import 'dart:ui' as ui;

import 'package:chess/features/board/fx_sprites.dart';
import 'package:chess/features/board/piece_art.dart';
import 'package:flutter/widgets.dart';

Color parseColor(Object? v, [Color fallback = const Color(0xFFFF00FF)]) {
  if (v is! String) return fallback;
  var s = v.trim();
  if (s.startsWith('#')) s = s.substring(1);
  if (s.length == 6) s = 'FF$s';
  final n = int.tryParse(s, radix: 16);
  return n == null ? fallback : Color(n);
}

List<Color> _colors(Object? v, List<Color> fallback) {
  if (v is! List || v.isEmpty) return fallback;
  return [for (final c in v) parseColor(c)];
}

/// Материал поверхности: рамки, поля.
final class SurfaceStyle {
  const SurfaceStyle(this.kind, this.colors, {this.stroke});

  /// `solid`, `tiles`, `wood`, `stripes`, `marble`.
  final String kind;
  final List<Color> colors;
  final Color? stroke;

  factory SurfaceStyle.fromJson(Object? json, SurfaceStyle fallback) {
    if (json is! Map) return fallback;
    return SurfaceStyle(
      json['kind'] as String? ?? fallback.kind,
      _colors(json['colors'], fallback.colors),
      stroke: json['stroke'] == null ? null : parseColor(json['stroke']),
    );
  }
}

final class CheckerStyle {
  const CheckerStyle(this.kind, this.colors, this.rim, this.rings);

  /// `pearl`, `obsidian`, `glaze`, `bone`, `cherry`, `amber`.
  final String kind;

  /// Градиент от центра к краю.
  final List<Color> colors;
  final Color rim;

  /// Кольца точения (0–2).
  final int rings;

  factory CheckerStyle.fromJson(Object? json, CheckerStyle fallback) {
    if (json is! Map) return fallback;
    return CheckerStyle(
      json['kind'] as String? ?? fallback.kind,
      _colors(json['colors'], fallback.colors),
      parseColor(json['rim'], fallback.rim),
      (json['rings'] as num?)?.toInt() ?? fallback.rings,
    );
  }
}

final class DiceStyle {
  const DiceStyle({
    required this.face,
    required this.faceOpacity,
    required this.pip,
    required this.edge,
    this.pipAlt,
    this.face2,
    this.square = false,
    this.gloss = false,
  });

  /// Второй цвет грани: градиент от [face] к нему (золото, рубин).
  final Color? face2;

  /// Квадратные точки и почти прямые углы («Пиксель»).
  final bool square;

  /// Блик на грани (кость, стекло, металл).
  final bool gloss;

  final Color face;
  final double faceOpacity;
  final Color pip;

  /// Второй цвет точек (изразцы: кобальт и терракота).
  final Color? pipAlt;
  final Color edge;

  factory DiceStyle.fromJson(Object? json, DiceStyle fallback) {
    if (json is! Map) return fallback;
    return DiceStyle(
      face: parseColor(json['face'], fallback.face),
      faceOpacity: (json['faceOpacity'] as num?)?.toDouble() ?? fallback.faceOpacity,
      pip: parseColor(json['pip'], fallback.pip),
      pipAlt: json['pipAlt'] == null ? null : parseColor(json['pipAlt']),
      edge: parseColor(json['edge'], fallback.edge),
    );
  }
}

/// Тема доски и интерфейса. Темы меняют только материалы и цвета: раскладка,
/// размеры и анимации одинаковы для всех.
final class BoardTheme {
  const BoardTheme({
    required this.id,
    required this.name,
    this.nameEn,
    required this.dark,
    required this.background,
    required this.surface,
    required this.text,
    required this.textMuted,
    required this.frame,
    required this.field,
    required this.pointA,
    required this.pointB,
    required this.bar,
    required this.squareLight,
    required this.squareDark,
    required this.lightChecker,
    required this.darkChecker,
    required this.dice,
    required this.accent,
    Color? accentText,
    required this.button,
    required this.onButton,
    required this.landing,
    required this.particles,
    this.largeUi = false,
    this.trail = 'none',
    this.winFx = 'fall',
    this.pieceArt,
    this.texture,
    this.textureImage,
    this.fx,
    this.battleArt,
    this.backdrop,
    this.backdropFx,
    this.headFont,
  }) : accentText = accentText ?? accent;

  /// Тема с предметами коллекции поверх: армия фигур, след хода, эффект
  /// победы. [pieceArt] `null` — классические фигуры.
  BoardTheme withCosmetics({
    DiceStyle? dice,
    String? trail,
    String? winFx,
    PieceArt? pieceArt,
    bool classicPieces = false,
    ui.Image? textureImage,
    FxSprites? fx,
    PieceArt? battleArt,
  }) =>
      BoardTheme(
        id: id,
        name: name,
        nameEn: nameEn,
        dark: dark,
        background: background,
        surface: surface,
        text: text,
        textMuted: textMuted,
        frame: frame,
        field: field,
        pointA: pointA,
        pointB: pointB,
        bar: bar,
        squareLight: squareLight,
        squareDark: squareDark,
        lightChecker: lightChecker,
        darkChecker: darkChecker,
        dice: dice ?? this.dice,
        accent: accent,
        accentText: accentText,
        button: button,
        onButton: onButton,
        landing: landing,
        particles: particles,
        largeUi: largeUi,
        trail: trail ?? this.trail,
        winFx: winFx ?? this.winFx,
        pieceArt: classicPieces ? null : (pieceArt ?? this.pieceArt),
        texture: texture,
        textureImage: textureImage ?? this.textureImage,
        fx: fx ?? this.fx,
        battleArt: battleArt ?? this.battleArt,
        backdrop: backdrop,
        backdropFx: backdropFx,
        headFont: headFont,
      );

  /// Та же тема с классическими фигурами: для мелких значков (взятые
  /// фигуры), где персонажа армии не разглядеть.
  BoardTheme get classic => pieceArt == null ? this : withCosmetics(classicPieces: true);

  final String id;
  final String name;

  /// Название по-английски; нет — показывается русское.
  final String? nameEn;

  /// Название на языке интерфейса (`ru`/`en`).
  String displayName(String lang) => lang == 'en' ? (nameEn ?? name) : name;
  final bool dark;
  final Color background;
  final Color surface;
  final Color text;
  final Color textMuted;
  final SurfaceStyle frame;
  final SurfaceStyle field;
  final Color pointA;
  final Color pointB;
  final Color bar;

  /// Клетки шахматной доски.
  final Color squareLight;
  final Color squareDark;
  final CheckerStyle lightChecker;
  final CheckerStyle darkChecker;
  final DiceStyle dice;
  final Color accent;

  /// Акцент для текста и иконок на фоне — с контрастом от 4.5:1. У светлых
  /// тем он темнее самого акцента.
  final Color accentText;
  final Color button;
  final Color onButton;

  /// Эффект приземления: `flash`, `ring`, `dust`.
  final String landing;
  final List<Color> particles;

  /// Устарело: размер интерфейса задаёт только настройка «Крупный
  /// интерфейс». Поле читается для совместимости с удалёнными темами.
  final bool largeUi;

  /// След летящей фигуры: `none`, `stardust`, `magic`, `shadow`, `ink`,
  /// `flame`, `ripple`, `wind`, `lightning`, `bats`, `snow`.
  final String trail;

  /// Эффект победы: `fall`, `crown`, `fireworks`, `starfall`, `snowfall`.
  final String winFx;

  /// Нарисованная армия фигур; `null` — классические фигуры кодом.
  final PieceArt? pieceArt;

  /// Текстурная доска: путь к картинке 8×8 (`assets/boards/<тема>.webp`).
  /// `null` — клетки цветами [squareLight]/[squareDark].
  final String? texture;

  /// Декодированная [texture] — её подставляет `currentThemeProvider` (и
  /// значок темы), пока она грузится — клетки цветами.
  final ui.Image? textureImage;

  /// Спрайты эффектов (искры, вспышки, дым); `null` — ещё грузятся.
  final FxSprites? fx;

  /// Армия для боя при взятии. Это выбранная армия, даже если на доске на
  /// время включены классические фигуры: бой всё равно идёт героями.
  final PieceArt? battleArt;

  /// Доски наборов: картинка за всем приложением (`assets/backdrops/…`),
  /// чуть заметная поверх цвета [background].
  final String? backdrop;

  /// Живой слой над фоном: `dust` — пылинки в лучах, `leaves` — листья и
  /// светлячки. `null` — без него.
  final String? backdropFx;

  /// Шрифт крупных заголовков темы (`Forum`, `MarckScript`); `null` — Onest.
  final String? headFont;

  /// Та же тема с декодированной текстурой.
  BoardTheme withTexture(ui.Image? image) => image == null ? this : withCosmetics(textureImage: image);

  /// Тема A «Ночь» — она же запасная, если JSON битый.
  static const BoardTheme night = BoardTheme(
    id: 'night',
    name: 'Ночь',
    nameEn: 'Night',
    dark: true,
    background: Color(0xFF0D1224),
    surface: Color(0xFF151B33),
    text: Color(0xFFE9ECF5),
    textMuted: Color(0xFF9AA3C0),
    frame: SurfaceStyle('solid', [Color(0xFF1A2140), Color(0xFF232B52)]),
    field: SurfaceStyle('solid', [Color(0xFF121833)]),
    pointA: Color(0xFF28315C),
    pointB: Color(0xFF9C7B4B),
    bar: Color(0xFF0D1224),
    squareLight: Color(0xFF8790B5),
    squareDark: Color(0xFF3B4573),
    lightChecker: CheckerStyle(
      'pearl',
      [Color(0xFFFFFFFF), Color(0xFFC9BFAE)],
      Color(0xFFE8E1D2),
      0,
    ),
    darkChecker: CheckerStyle(
      'obsidian',
      [Color(0xFF4A5578), Color(0xFF0A0D18)],
      Color(0xFF5B7BD5),
      0,
    ),
    dice: DiceStyle(
      face: Color(0xFF2A3566),
      faceOpacity: 0.92,
      pip: Color(0xFFF2B35B),
      edge: Color(0xFF8FA2D8),
    ),
    accent: Color(0xFFF2B35B),
    button: Color(0xFFF2B35B),
    onButton: Color(0xFF1A1405),
    landing: 'flash',
    particles: [Color(0xFFF2B35B), Color(0xFFFFE2B0), Color(0xFF8FA2D8)],
  );

  factory BoardTheme.fromJson(Map<String, Object?> j) {
    const d = night;
    return BoardTheme(
      id: j['id'] as String? ?? d.id,
      name: j['name'] as String? ?? d.name,
      nameEn: j['nameEn'] as String?,
      dark: j['dark'] as bool? ?? d.dark,
      background: parseColor(j['background'], d.background),
      surface: parseColor(j['surface'], d.surface),
      text: parseColor(j['text'], d.text),
      textMuted: parseColor(j['textMuted'], d.textMuted),
      frame: SurfaceStyle.fromJson(j['frame'], d.frame),
      field: SurfaceStyle.fromJson(j['field'], d.field),
      pointA: parseColor(j['pointA'], d.pointA),
      pointB: parseColor(j['pointB'], d.pointB),
      bar: parseColor(j['bar'], d.bar),
      // Удалённая тема без клеток (написана для Нард) — клетки из её поля и
      // пунктов.
      squareLight: j['squareLight'] == null
          ? Color.lerp(SurfaceStyle.fromJson(j['field'], d.field).colors.first, parseColor(j['text'], d.text), 0.45)!
          : parseColor(j['squareLight']),
      squareDark: parseColor(j['squareDark'], parseColor(j['pointA'], d.pointA)),
      lightChecker: CheckerStyle.fromJson(j['lightChecker'], d.lightChecker),
      darkChecker: CheckerStyle.fromJson(j['darkChecker'], d.darkChecker),
      dice: DiceStyle.fromJson(j['dice'], d.dice),
      accent: parseColor(j['accent'], d.accent),
      accentText: j['accentText'] == null
          ? null
          : parseColor(j['accentText'], parseColor(j['accent'], d.accent)),
      button: parseColor(j['button'], d.button),
      onButton: parseColor(j['onButton'], d.onButton),
      landing: j['landing'] as String? ?? d.landing,
      particles: _colors(j['particles'], d.particles),
      largeUi: j['largeUi'] as bool? ?? false,
      texture: j['texture'] as String?,
      backdrop: j['backdrop'] as String?,
      backdropFx: j['backdropFx'] as String?,
      headFont: j['headFont'] as String?,
    );
  }

  static BoardTheme? tryParse(String source) {
    try {
      final j = jsonDecode(source);
      if (j is! Map) return null;
      return BoardTheme.fromJson(j.cast<String, Object?>());
    } on FormatException {
      return null;
    }
  }
}

/// Встроенные темы в порядке показа в «Стилях».
const List<String> kBundledThemeIds = [
  'night',
  'tiles',
  'sakura',
  'courtyard',
  'marble',
  'malachite',
  'desert',
  'walnut',
  'amber',
  'ocean',
  'ice',
  'neon',
  // Доски наборов: открываются набором («Коллекция» → «Наборы»).
  'forum',
  'forest',
  // Сезонные: открываются заданиями ивентов.
  'halloween',
  'winter',
];

/// Наборы кубиков из коллекции. `theme` (и всё незнакомое) — кубики доски.
DiceStyle diceSkin(String key, DiceStyle base) => switch (key) {
      'bone' => const DiceStyle(
          face: Color(0xFFF4ECDA),
          face2: Color(0xFFDCCFB2),
          faceOpacity: 1,
          pip: Color(0xFF1E1812),
          edge: Color(0xFFB9A987),
          gloss: true,
        ),
      'glass' => const DiceStyle(
          face: Color(0xFFCDEBF7),
          faceOpacity: 0.45,
          pip: Color(0xFF0E2A3A),
          edge: Color(0xFFEAF8FF),
          gloss: true,
        ),
      'pixel' => const DiceStyle(
          face: Color(0xFFFFFFFF),
          faceOpacity: 1,
          pip: Color(0xFF111111),
          pipAlt: Color(0xFFE0282E),
          edge: Color(0xFF111111),
          square: true,
        ),
      'gold' => const DiceStyle(
          face: Color(0xFFF2CB63),
          face2: Color(0xFFB27A1C),
          faceOpacity: 1,
          pip: Color(0xFF3A2806),
          edge: Color(0xFFFFE7A3),
          gloss: true,
        ),
      'ruby' => const DiceStyle(
          face: Color(0xFFD42A48),
          face2: Color(0xFF7C0B22),
          faceOpacity: 0.92,
          pip: Color(0xFFFFF0F2),
          edge: Color(0xFFFF93A5),
          gloss: true,
        ),
      _ => base,
    };

Future<Map<String, BoardTheme>> loadBundledThemes(AssetBundle bundle) async {
  // Все темы читаются параллельно; порядок в словаре — как в списке.
  final loaded = await Future.wait([
    for (final id in kBundledThemeIds)
      bundle.loadString('assets/themes/$id.json').then<BoardTheme?>(BoardTheme.tryParse).catchError(
            // Битая тема не роняет приложение: её просто нет в списке.
            (Object _) => null,
          ),
  ]);
  final out = <String, BoardTheme>{
    for (final t in loaded.nonNulls) t.id: t,
  };
  out.putIfAbsent('night', () => BoardTheme.night);
  return out;
}

/// Тема в дереве виджетов.
class BoardThemeScope extends InheritedWidget {
  const BoardThemeScope({super.key, required this.theme, required super.child});

  final BoardTheme theme;

  static BoardTheme of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BoardThemeScope>()?.theme ??
      BoardTheme.night;

  @override
  bool updateShouldNotify(BoardThemeScope oldWidget) => oldWidget.theme != theme;
}
