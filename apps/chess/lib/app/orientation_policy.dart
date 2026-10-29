import 'dart:ui' show FlutterView;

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

/// Ориентация по размеру экрана, а не по типу устройства.
///
/// Решение принимается один раз на экран — пару его сторон — и дальше не
/// пересматривается: иначе на границе правило качалось бы (в альбомной
/// закрепили портрет, в портрете оценка альбомной чуть другая — открепили).
/// Складное устройство меняет экран при складывании, и для нового экрана
/// решение принимается заново.
///
/// На iPhone Duo внутренний экран поддерживаемые ориентации не учитывает
/// (Apple, Tech Talk 111461), внешний — учитывает как обычный iPhone; оба
/// случая правило покрывает: внутренний оно и так не закрепляет.
final class OrientationPolicy {
  OrientationPolicy({Future<void> Function(List<DeviceOrientation>)? apply})
      : _apply = apply ?? SystemChrome.setPreferredOrientations;

  final Future<void> Function(List<DeviceOrientation>) _apply;
  final _byScreen = <(int, int), bool>{};
  bool? _locked;

  /// Закреплён ли сейчас портрет; `null` — ещё ничего не решено.
  bool? get locked => _locked;

  Future<void> update(Size window, EdgeInsets padding) async {
    if (window.isEmpty) return;
    final key = (window.longestSide.round(), window.shortestSide.round());
    final lock = _byScreen.putIfAbsent(key, () => locksPortrait(window, padding));
    if (lock == _locked) return;
    _locked = lock;
    await _apply(lock ? const [DeviceOrientation.portraitUp] : const []);
  }

  /// То же по окну приложения.
  Future<void> updateFromView(FlutterView view) {
    if (!_mobile) return Future.value();
    final dpr = view.devicePixelRatio;
    return update(
      view.physicalSize / dpr,
      EdgeInsets.fromViewPadding(view.padding, dpr),
    );
  }

  /// Окно десктопа поворачивать некуда.
  static bool get _mobile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);
}

final orientationPolicy = OrientationPolicy();
