import 'dart:ui';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

/// Окно складного устройства в логических точках: размер, безопасная зона и
/// сгиб, если устройство его сообщает.
///
/// Откуда цифры:
/// * iPhone Duo — симулятор Xcode 27.1. Внешний экран снят зондом
///   `MediaQuery` в этой ветке, внутренний — замеры `adaptive_nav`
///   (`test/_harness/resize.dart`): без Simulator.app внутренний экран в
///   симуляторе не раскрыть. Плотность экрана — 3, как в профиле симулятора.
/// * Android — профили эмуляторов Android Studio (`devices.xml` из
///   sdklib и скины `skins/pixel_fold`). Безопасная зона там зависит от
///   системных панелей, а не от профиля: здесь 24 сверху и снизу — строка
///   состояния и жестовая навигация.
final class FoldWindow {
  const FoldWindow(
    this.id,
    this.size, {
    this.padding = EdgeInsets.zero,
    this.dpr = 2.625,
    this.fold,
  });

  final String id;
  final Size size;
  final EdgeInsets padding;
  final double dpr;

  /// Сгиб в логических координатах окна; только полусложенная поза.
  final Rect? fold;

  /// Ставит окно в тест. [density] — плотность вместо настоящей: эталонам
  /// хватает 1.5, а файлы в 3× тяжелее вчетверо. Раскладка от неё не
  /// зависит — она в логических точках.
  void apply(WidgetTester tester, {double? density}) {
    final dpr = density ?? this.dpr;
    tester.view.physicalSize = size * dpr;
    tester.view.devicePixelRatio = dpr;
    tester.view.padding = FakeViewPadding(
      left: padding.left * dpr,
      top: padding.top * dpr,
      right: padding.right * dpr,
      bottom: padding.bottom * dpr,
    );
    tester.view.viewPadding = tester.view.padding;
    final f = fold;
    tester.view.displayFeatures = [
      if (f != null)
        // Движок отдаёт сгиб уже в логических точках (`hooks.dart` делит
        // на плотность), и подставляется он туда же.
        DisplayFeature(
          bounds: f,
          type: DisplayFeatureType.fold,
          state: DisplayFeatureState.postureHalfOpened,
        ),
    ];
    addTearDown(tester.view.reset);
  }

  @override
  String toString() => id;
}

const _android = EdgeInsets.only(top: 24, bottom: 24);

const kDuoOuter = FoldWindow('duo_outer', Size(466, 678),
    padding: EdgeInsets.only(right: 84, bottom: 34), dpr: 3);
const kDuoOuterLandscape = FoldWindow('duo_outer_landscape', Size(678, 466),
    padding: EdgeInsets.only(left: 84, bottom: 34), dpr: 3);
const kDuoInnerPortrait = FoldWindow('duo_inner_portrait', Size(669, 951),
    padding: EdgeInsets.only(top: 82, bottom: 34), dpr: 3);
const kDuoInnerLandscape = FoldWindow('duo_inner_landscape', Size(951, 669),
    padding: EdgeInsets.only(right: 84, bottom: 34), dpr: 3);

/// «7.6" Fold-in with outer display» — так Android Studio представляет
/// книжку вроде Galaxy Z Fold: 1768×2208 и 884×2208 px при 420 dpi.
const kFold76Outer = FoldWindow('fold76_outer', Size(337, 841), padding: _android);
const kFold76Inner = FoldWindow('fold76_inner', Size(673, 841), padding: _android);

/// Pixel Fold: внутренний 2208×1840 px, внешний (скин `closed`)
/// 1080×2092 px, 420 dpi.
const kPixelFoldOuter = FoldWindow('pixelfold_outer', Size(411, 797), padding: _android);
const kPixelFoldInner = FoldWindow('pixelfold_inner', Size(841, 701), padding: _android);

/// «6.7" Horizontal Fold-in» (раскладушка вроде Flip): 1080×2636 px при
/// xxhdpi, сгиб поперёк на 1318 px. Полусложенная — поза «на столе».
const kFlipTabletop = FoldWindow('flip_tabletop', Size(360, 879),
    padding: _android, dpr: 3, fold: Rect.fromLTWH(0, 439, 360, 0));

/// Внутренний экран книжки, повёрнутый и полусложенный ноутбуком.
const kFold76Tabletop = FoldWindow('fold76_tabletop', Size(841, 673),
    padding: _android, fold: Rect.fromLTWH(0, 336.5, 841, 0));

const kFoldWindows = [
  kDuoOuter,
  kDuoInnerPortrait,
  kDuoInnerLandscape,
  kFold76Outer,
  kFold76Inner,
  kPixelFoldOuter,
  kPixelFoldInner,
  kFlipTabletop,
  kFold76Tabletop,
];
