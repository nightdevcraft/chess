import 'dart:ui';

import 'package:adaptive_nav/adaptive_nav.dart';
import 'package:flutter/widgets.dart';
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

/// Поза iPhone Duo для теста: окно, безопасная зона, дисплей и то, что о ней
/// сообщает adaptive_nav_ios ([SystemGeometry]).
///
/// Числа — таблица «iPhone Duo» в README adaptive_nav 0.15.1 (симулятор
/// Xcode 27.1, iOS 27.1): безопасная зона с полосой «домой» снизу, как на
/// симуляторе. Полуоткрытые позы отдельно не снимаются: выглядят как
/// плоские (раскладка от сгиба не зависит). Сгиб UIKit сообщает
/// полосой в 40 pt и активным — только пока устройство полуоткрыто.
final class DuoPose {
  const DuoPose(
    this.id,
    this.name,
    this.size,
    this.padding, {
    required this.display,
    required this.system,
  });

  /// Имя файла эталона: `goldens/duo/<id>_<экран>.png`.
  final String id;
  final String name;
  final Size size;
  final EdgeInsets padding;

  /// Дисплей: им шелл отличает внешний экран от внутреннего.
  final Size display;
  final SystemGeometry system;

  /// Ставит окно в тест. Эталонам хватает плотности 1.5: раскладка — в
  /// логических точках.
  void apply(WidgetTester tester, {double dpr = 1.5}) {
    tester.view.physicalSize = size * dpr;
    tester.view.devicePixelRatio = dpr;
    tester.view.padding = FakeViewPadding(
      left: padding.left * dpr,
      top: padding.top * dpr,
      right: padding.right * dpr,
      bottom: padding.bottom * dpr,
    );
    tester.view.viewPadding = tester.view.padding;
    tester.view.display.size = display * dpr;
    tester.view.display.devicePixelRatio = dpr;
    addTearDown(tester.view.reset);
    addTearDown(tester.view.display.reset);
  }

  /// [app] с тем, что сообщил бы adaptive_nav_ios.
  Widget wrap(Widget app) => SystemGeometryScope(geometry: system, child: app);

  @override
  String toString() => id;
}

const _outer = Size(466, 678);
const _outerLandscape = Size(678, 466);
const _inner = Size(669, 951);
const _innerLandscape = Size(951, 669);

/// Сгиб внутреннего экрана: в альбомной — вертикальный, по середине окна; в
/// портрете — горизонтальный.
const kDuoLandscapeFold = Rect.fromLTRB(455.5, 0, 495.5, 669);
const kDuoPortraitFold = Rect.fromLTRB(0, 455.5, 669, 495.5);

const kDuoPoseOuterPortrait = DuoPose(
  'outer_portrait',
  'внешний, портрет',
  _outer,
  EdgeInsets.only(right: 84, bottom: 34),
  display: _outer,
  system: SystemGeometry(verticalBar: ChromePlacement.right, statusArea: Rect.fromLTRB(382, 0, 466, 170)),
);

const kDuoPoseOuterLandscapeLeft = DuoPose(
  'outer_landscape_left',
  'внешний, альбом, колонка слева',
  _outerLandscape,
  EdgeInsets.only(left: 84, bottom: 34),
  display: _outer,
  system: SystemGeometry(verticalBar: ChromePlacement.left, statusArea: Rect.fromLTRB(0, 0, 84, 82)),
);

const kDuoPoseOuterLandscapeRight = DuoPose(
  'outer_landscape_right',
  'внешний, альбом, колонка справа',
  _outerLandscape,
  EdgeInsets.only(right: 84, bottom: 34),
  display: _outer,
  system: SystemGeometry(verticalBar: ChromePlacement.right, statusArea: Rect.fromLTRB(594, 384, 678, 466)),
);

const kDuoPoseInnerPortrait = DuoPose(
  'inner_portrait',
  'внутренний, портрет, плоско',
  _inner,
  EdgeInsets.only(top: 82, bottom: 34),
  display: _inner,
  system: SystemGeometry(statusArea: Rect.fromLTRB(535, 0, 669, 82)),
);

const kDuoPoseInnerPortraitHalfOpen = DuoPose(
  'inner_portrait_half_open',
  'внутренний, портрет, полуоткрыт',
  _inner,
  EdgeInsets.only(top: 82, bottom: 34),
  display: _inner,
  system: SystemGeometry(statusArea: Rect.fromLTRB(535, 0, 669, 82), folds: [kDuoPortraitFold]),
);

const kDuoPoseInnerLandscape = DuoPose(
  'inner_landscape',
  'внутренний, альбом, плоско',
  _innerLandscape,
  EdgeInsets.only(right: 84, bottom: 34),
  display: _innerLandscape,
  system: SystemGeometry(verticalBar: ChromePlacement.right, statusArea: Rect.fromLTRB(867, 0, 951, 120)),
);

const kDuoPoseInnerLandscapeHalfOpen = DuoPose(
  'inner_landscape_half_open',
  'внутренний, альбом, полуоткрыт',
  _innerLandscape,
  EdgeInsets.only(right: 84, bottom: 34),
  display: _innerLandscape,
  system: SystemGeometry(
    verticalBar: ChromePlacement.right,
    statusArea: Rect.fromLTRB(867, 0, 951, 120),
    folds: [kDuoLandscapeFold],
  ),
);

const kDuoPoses = [
  kDuoPoseOuterPortrait,
  kDuoPoseOuterLandscapeLeft,
  kDuoPoseOuterLandscapeRight,
  kDuoPoseInnerPortrait,
  kDuoPoseInnerLandscape,
];
