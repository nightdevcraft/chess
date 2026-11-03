import 'dart:ui' show FlutterView;

import 'package:adaptive_nav/adaptive_nav.dart' show SystemGeometry, kVerticalBarInset;
import 'package:chess/features/game/game_layout.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Закреплять ли портрет на экране [window] с безопасной зоной [padding]:
/// только если в альбомной лучшая раскладка партии даёт ряд доски меньше
/// [kComfortRow]. Обычный телефон и внешние экраны складных — да; планшет,
/// внутренние экраны iPhone Duo и Galaxy Fold — нет.
bool locksPortrait(Size window, EdgeInsets padding) =>
    landscapeRow(window, padding) < kComfortRow;

/// Системная колонка сбоку окна — iPhone Duo, оба его экрана в любой позе,
/// кроме внутреннего в портрете. Тот же признак, что у шелла adaptive_nav:
/// сторону называет adaptive_nav_ios ([SystemGeometry.verticalBar]), а без
/// него — односторонний отступ не уже [kVerticalBarInset]. У iPhone с
/// вырезом в альбомной отступы с обеих сторон, у вырезов Android они уже.
bool hasSideSystemBar(EdgeInsets padding, SystemGeometry? system) =>
    system?.verticalBar != null ||
    (padding.left >= kVerticalBarInset) != (padding.right >= kVerticalBarInset);

/// Дисплей iPhone Duo: короткая сторона между iPhone (до 440 pt) и iPad (от
/// 744) — внешний 466, внутренний 669. Им Duo узнаётся и до первого кадра,
/// пока отступа колонки ещё нет: иначе внешний экран при запуске успевал
/// закрепить портрет. Flutter на Duo сообщает в `View.display` внешний
/// дисплей и на внутреннем экране — оба в этом промежутке.
bool isDuoDisplay(Size display) => display.shortestSide > 450 && display.shortestSide < 744;

/// Какие ориентации разрешить: `[portraitUp]` — закрепить портрет, пустой
/// список — все из Info.plist (на iPhone: портрет, перевёрнутый портрет, если
/// устройство его поддерживает, и альбом в обе стороны).
///
/// [duo] — iPhone Duo: ничего не закрепляется ни на одном экране и ни в
/// одной позе.
List<DeviceOrientation> orientationsFor(Size window, EdgeInsets padding, {bool duo = false}) =>
    !duo && locksPortrait(window, padding) ? const [DeviceOrientation.portraitUp] : const [];

/// Ориентация по размеру экрана, а не по типу устройства.
///
/// Решение принимается один раз на экран — пару его сторон — и дальше не
/// пересматривается: иначе на границе правило качалось бы (в альбомной
/// закрепили портрет, в портрете оценка альбомной чуть другая — открепили).
/// Складное устройство меняет экран при складывании, и для нового экрана
/// решение принимается заново.
///
/// iPhone Duo портрет не закрепляет ни на одном экране: внутренний
/// поддерживаемые ориентации не учитывает вовсе (Apple, Tech Talk 111461), а
/// на внешнем в альбомной колонка уходит вбок, и партия помещается
/// (эталоны `test/golden/duo_test.dart`). Оценка [locksPortrait] этого не видит: она
/// поворачивает отступ колонки наверх. Поэтому экран с системной колонкой
/// сбоку ([hasSideSystemBar]) на iOS не закрепляется. Android — как был.
final class OrientationPolicy {
  OrientationPolicy({Future<void> Function(List<DeviceOrientation>)? apply})
      : _apply = apply ?? SystemChrome.setPreferredOrientations;

  final Future<void> Function(List<DeviceOrientation>) _apply;
  final _byScreen = <(int, int, bool), bool>{};
  bool? _locked;

  /// Закреплён ли сейчас портрет; `null` — ещё ничего не решено.
  bool? get locked => _locked;

  /// [sideBar] — iPhone Duo (колонка сбоку или дисплей Duo): портрет не
  /// закрепляется.
  Future<void> update(Size window, EdgeInsets padding, {bool sideBar = false}) async {
    if (window.isEmpty) return;
    final key = (window.longestSide.round(), window.shortestSide.round(), sideBar);
    final lock = _byScreen.putIfAbsent(key, () => orientationsFor(window, padding, duo: sideBar).isNotEmpty);
    if (lock == _locked) return;
    _locked = lock;
    await _apply(lock ? const [DeviceOrientation.portraitUp] : const []);
  }

  /// То же по окну приложения. [system] — что сообщил adaptive_nav_ios; до
  /// первого кадра его ещё нет, и Duo видно по отступу колонки или по
  /// дисплею ([isDuoDisplay]).
  Future<void> updateFromView(FlutterView view, {SystemGeometry? system}) {
    if (!_mobile) return Future.value();
    final dpr = view.devicePixelRatio;
    final padding = EdgeInsets.fromViewPadding(view.padding, dpr);
    final display = view.display;
    return update(
      view.physicalSize / dpr,
      padding,
      sideBar: defaultTargetPlatform == TargetPlatform.iOS &&
          (hasSideSystemBar(padding, system) || isDuoDisplay(display.size / display.devicePixelRatio)),
    );
  }

  /// Окно десктопа поворачивать некуда.
  static bool get _mobile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);
}

final orientationPolicy = OrientationPolicy();
