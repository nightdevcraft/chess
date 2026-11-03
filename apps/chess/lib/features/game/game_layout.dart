import 'dart:math';
import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:chess/features/board/board_geometry.dart';
import 'package:flutter/widgets.dart';

/// Раскладка экрана партии — по размеру и форме его области (за вычетом
/// безопасной зоны), а не по модели устройства.
///
/// * [phone] — высокий узкий экран: панель сверху, доска, кнопки снизу.
/// * [compact] — та же колонка с ужатыми строкой статуса и кнопками: низкий
///   широкий телефон (внешний экран iPhone Duo, iPhone SE) и почти
///   квадратный средний экран (внутренний Duo и Galaxy Fold в портрете).
///   Доска там упирается в высоту, и каждый пункт высоты — это ряд.
/// * [tablet] — высокий планшет: колонка с полями.
/// * [wide] — планшет и десктоп в альбомной: горизонтальная доска и боковая
///   панель 320 pt.
/// * [wideLow] — широкий и низкий экран, где боковая панель съела бы ряд
///   (внутренний Duo в альбомной, Pixel Fold): горизонтальная доска во всю
///   ширину, всё остальное — одной строкой под ней.
/// * [tabletop] — полусложенное устройство с поперечным сгибом: доска над
///   сгибом, кнопки под ним.
enum GameLayout { phone, compact, tablet, wide, wideLow, tabletop }

/// Ряд пункта, ниже которого пальцу тесно: столько же, сколько минимальная
/// зона нажатия.
const double kComfortRow = 44;

/// Ширина боковой панели в [GameLayout.wide] и поля вокруг неё и доски.
const double kSidePanelWidth = 320;
const EdgeInsets kWideBoardPadding = EdgeInsets.fromLTRB(20, 16, 12, 16);

/// Поля [GameLayout.wideLow] и зазор между доской и строкой под ней.
const EdgeInsets kLowPadding = EdgeInsets.fromLTRB(16, 10, 16, 10);
const double kLowGap = 10;

/// Высота строки под доской в [GameLayout.wideLow] при высоте кнопки [button].
double lowBarHeight(double button) => button + 16;

/// Отступ от сгиба: ни доска, ни кнопки не подходят к нему ближе.
const double kFoldClearance = 12;

/// Высота служебных строк колонки — панели сверху, сообщения и кнопок —
/// при высоте кнопки [button]. Обычная колонка: 54 + 30 + (button + 6 + 18)
/// и две полосы игроков по 36; ужатая: 48 + 30 + (button + 10) и две по 28.
/// Сообщение в обеих — до двух строк в 30 pt (в ужатой шрифт мельче, и
/// вторая строка не раздвигает колонку).
double columnChrome(double button, {required bool compact}) =>
    compact ? 48 + 30 + button + 10 + 2 * 28 : 54 + 30 + button + 24 + 2 * 36;

/// Горизонтальные поля доски в колонке.
double columnSide(GameLayout l, double width) =>
    l == GameLayout.tablet || (l == GameLayout.compact && width >= 600) ? 24 : 8;

/// Поперечный сгиб полусложенного устройства в координатах области партии
/// ([origin] — её левый верхний угол в окне). Продольный сгиб и раскрытое
/// устройство — `null`: доску делить нечем.
///
/// iOS список не заполняет (на iPhone Duo нет данных о сгибе), так что поза
/// «на столе» там не включается.
({double top, double bottom})? tabletopFold(List<DisplayFeature> features, Size area, {Offset origin = Offset.zero}) {
  for (final f in features) {
    if (f.type != DisplayFeatureType.fold && f.type != DisplayFeatureType.hinge) continue;
    if (f.state != DisplayFeatureState.postureHalfOpened) continue;
    final b = f.bounds.shift(-origin);
    // Поперёк — во всю ширину области и не выше её.
    if (b.width < area.width * 0.9 || b.height > area.height / 4) continue;
    if (b.top <= 0 || b.bottom >= area.height) continue;
    return (top: b.top, bottom: b.bottom);
  }
  return null;
}

/// Высота ряда доски, вписанной в [area]: вертикальная доска ограничена
/// высотой и шириной в своих рядах, горизонтальная — наоборот.
double boardRow(Size area, {required bool horizontal}) {
  if (area.isEmpty) return 0;
  final (along, across) = horizontal ? (area.width, area.height) : (area.height, area.width);
  return min(along / BoardGeometry.hUnits, across / BoardGeometry.wUnits);
}

/// Область доски в раскладке [l] на области партии [size].
Size boardArea(GameLayout l, Size size, {double button = 50, ({double top, double bottom})? fold}) {
  switch (l) {
    case GameLayout.wide:
      return Size(
        size.width - kSidePanelWidth - kWideBoardPadding.horizontal,
        size.height - kWideBoardPadding.vertical,
      );
    case GameLayout.wideLow:
      return Size(
        size.width - kLowPadding.horizontal,
        size.height - kLowPadding.vertical - kLowGap - lowBarHeight(button),
      );
    case GameLayout.tabletop:
      final top = fold?.top ?? size.height / 2;
      return Size(size.width - 16, max(0.0, top - kFoldClearance - 8));
    case GameLayout.phone || GameLayout.compact || GameLayout.tablet:
      return Size(
        size.width - 2 * columnSide(l, size.width),
        size.height - columnChrome(button, compact: l == GameLayout.compact),
      );
  }
}

/// Лежит ли доска горизонтально в раскладке [l].
bool boardHorizontal(GameLayout l, Size size, {double button = 50, ({double top, double bottom})? fold}) => switch (l) {
  GameLayout.wide || GameLayout.wideLow => true,
  GameLayout.tabletop => () {
    final a = boardArea(l, size, button: button, fold: fold);
    return boardRow(a, horizontal: true) > boardRow(a, horizontal: false);
  }(),
  _ => false,
};

/// Ряд доски в раскладке [l].
double layoutRow(GameLayout l, Size size, {double button = 50, ({double top, double bottom})? fold}) {
  final a = boardArea(l, size, button: button, fold: fold);
  return boardRow(
    a,
    horizontal: boardHorizontal(l, size, button: button, fold: fold),
  );
}

/// Выбор раскладки. Порядок:
/// 1. Поперечный сгиб — [GameLayout.tabletop].
/// 2. Альбомная от 900 pt, если с боковой панелью ряд не меньше
///    [kComfortRow], — [GameLayout.wide] (планшет, десктоп).
/// 3. Любая альбомная, где доска во всю ширину даёт ряд от [kComfortRow], —
///    [GameLayout.wideLow].
/// 4. Сторона от 600 pt — планшетная колонка: [GameLayout.tablet], а у почти
///    квадратного (высота меньше 1.35 ширины) — [GameLayout.compact].
/// 5. Телефон: высота от 1.8 ширины — [GameLayout.phone], ниже —
///    [GameLayout.compact].
///
/// [preferWide] — iPhone Duo: в альбомном окне доска во всю ширину со
/// строкой под ней ([GameLayout.wideLow]), как на внутреннем экране в
/// альбоме, даже если ряд меньше [kComfortRow], — когда так он крупнее, чем
/// в колонке (внешний экран в альбоме).
GameLayout gameLayoutFor(
  Size size, {
  double button = 50,
  ({double top, double bottom})? fold,
  bool preferWide = false,
}) {
  if (fold != null) return GameLayout.tabletop;
  final landscape = size.width >= size.height * 1.05;
  if (landscape && size.width >= 900 && layoutRow(GameLayout.wide, size, button: button) >= kComfortRow) {
    return GameLayout.wide;
  }
  if (landscape && layoutRow(GameLayout.wideLow, size, button: button) >= kComfortRow) {
    return GameLayout.wideLow;
  }
  if (preferWide &&
      landscape &&
      layoutRow(GameLayout.wideLow, size, button: button) > layoutRow(GameLayout.compact, size, button: button)) {
    return GameLayout.wideLow;
  }
  if (size.shortestSide >= 600) {
    return size.height < size.width * 1.35 ? GameLayout.compact : GameLayout.tablet;
  }
  return size.height < size.width * 1.8 ? GameLayout.compact : GameLayout.phone;
}

/// Лучший ряд доски, если повернуть окно [window] с безопасной зоной
/// [padding] в альбомную: от него зависит, закреплять ли портрет.
///
/// Безопасная зона поворачивается вместе с устройством (верх портрета
/// становится левым краем альбомной) — точнее не узнать, не повернув.
double landscapeRow(Size window, EdgeInsets padding, {double button = 50}) {
  final portrait = window.height > window.width;
  final w = portrait ? window.height : window.width;
  final h = portrait ? window.width : window.height;
  final p = portrait ? EdgeInsets.fromLTRB(padding.top, padding.right, padding.bottom, padding.left) : padding;
  final area = Size(w - p.horizontal, h - p.vertical);
  if (area.isEmpty) return 0;
  return layoutRow(gameLayoutFor(area, button: button), area, button: button);
}
