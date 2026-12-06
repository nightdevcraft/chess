import 'dart:math' as math;

import 'package:adaptive_nav/adaptive_nav.dart';
import 'package:flutter/material.dart';

/// Это iPhone Duo: о системной колонке или сгибе сообщил adaptive_nav_ios.
/// Внутренний экран в портрете колонки не имеет — его узнаём по короткой
/// стороне (669; у iPad от 744, у iPhone до 440) и статус-зоне.
///
/// Короткая сторона — наибольшая из дисплея и окна: на iPhone Duo Flutter
/// сообщает в `View.display` внешний дисплей (466 × 678), даже когда
/// приложение на внутреннем (симулятор, iOS 27.1). Окно на внутреннем
/// экране — 669, а iPad по-прежнему отсекается своим дисплеем.
bool isDuo(SystemGeometry? system, Size display, [Size? window]) {
  if (system == null) return false;
  if (system.verticalBar != null || system.folds.isNotEmpty) return true;
  final short = math.max(display.shortestSide, window?.shortestSide ?? 0);
  return system.statusArea != null && short >= kCompactDisplayShortSide && short < 700;
}

/// Что экрану знать о позе iPhone Duo. Правила раскладки под Duo собраны
/// здесь и в [DuoFrame]; экраны только читают. На любом другом устройстве —
/// [DuoLayout.none], и раскладка прежняя.
@immutable
final class DuoLayout {
  const DuoLayout({
    this.duo = false,
    this.lowWide = false,
    this.statusBottom = 0,
    this.homeInset = 0,
  });

  static const none = DuoLayout();

  /// iPhone Duo.
  final bool duo;

  /// Низкое широкое окно: внешний экран в альбоме. Экраны берут раскладку, которую на iPad и Mac
  /// дают такой же форме: доска поперёк, текст сбоку, списки в ширину.
  final bool lowWide;

  /// Шапка в строке статуса: где кончается статус-зона. Ниже — свободно во
  /// всю ширину.
  final double statusBottom;

  /// Полоса «домой» снизу. Страницы разделов её не обходят — списки
  /// прокручиваются под неё и добавляют её к своему нижнему полю, а кнопки
  /// внизу экрана встают над ней.
  final double homeInset;

  static DuoLayout of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_DuoScope>()?.layout ?? none;

  /// Сколько правого конца шапки занимают часы: на внутреннем экране в
  /// портрете это сообщает пакет ([StatusRowScope]), иначе ноль.
  static double statusReserveOf(BuildContext context) => StatusRowScope.trailingReserveOf(context);

  /// Нижнее поле списка на странице раздела: своё [base] плюс полоса «домой».
  static double scrollEnd(BuildContext context, double base) => base + math.max(of(context).homeInset, MediaQuery.paddingOf(context).bottom);

  @override
  bool operator ==(Object other) =>
      other is DuoLayout &&
      other.duo == duo &&
      other.lowWide == lowWide &&
      other.statusBottom == statusBottom &&
      other.homeInset == homeInset;

  @override
  int get hashCode => Object.hash(duo, lowWide, statusBottom, homeInset);
}

/// Окно iPhone Duo для всего приложения: над шеллом, в `MaterialApp.builder`.
///
/// Раскладку приложение не меняет: полуоткрытый внутренний экран — то же
/// окно, что плоский, интерфейс на всё окно. Рамка только сообщает экранам
/// [DuoLayout] и держит приложение под одним ключом.
///
/// Дерево одно и то же в любой позе — меняются только числа, — поэтому
/// партия, прокрутка, вкладка, введённое и открытый лист переживают поворот
/// и складывание. На не-Duo рамка ничего не добавляет.
class DuoFrame extends StatefulWidget {
  const DuoFrame({super.key, required this.background, required this.child});

  /// Фон окна.
  final Color background;
  final Widget child;

  @override
  State<DuoFrame> createState() => _DuoFrameState();
}

class _DuoFrameState extends State<DuoFrame> {
  /// Всё приложение под рамкой. Ветка дерева у Duo и не-Duo разная (на не-Duo
  /// рамка не добавляет слоёв), и узнаётся Duo по геометрии, которая приходит
  /// не в первом кадре. С ключом приложение при смене ветки переезжает, а не
  /// создаётся заново: партия, экраны и листы остаются.
  final _app = GlobalKey(debugLabel: 'duo app');

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final window = mq.size;
    final system = SystemGeometryScope.maybeOf(context);
    final display = View.maybeOf(context)?.display;
    final duo = isDuo(system, display == null ? window : display.size / display.devicePixelRatio, window);
    final app = KeyedSubtree(key: _app, child: widget.child);
    // Не Duo — ни слоя, ни рамки: дерево и картинка ровно прежние.
    if (!duo) return _DuoScope(layout: DuoLayout.none, child: app);
    return ColoredBox(
      color: widget.background,
      child: _DuoScope(layout: _layout(mq, system), child: app),
    );
  }

  DuoLayout _layout(MediaQueryData mq, SystemGeometry? system) {
    final window = mq.size;
    final ios = Theme.of(context).platform == TargetPlatform.iOS;
    // Шапку в строку статуса поднимает пакет — на внутреннем экране в
    // портрете; здесь только запоминаем, где кончаются часы.
    final lifted = ios &&
        mq.padding.top >= kPhoneStatusBarInset &&
        mq.padding.left < kVerticalBarInset &&
        mq.padding.right < kVerticalBarInset &&
        window.width <= window.height &&
        window.width - mq.padding.horizontal >= kCompactWidthBreakpoint;
    return DuoLayout(
      duo: true,
      lowWide: window.width > window.height && window.height - mq.padding.vertical < 560,
      statusBottom: lifted ? (system?.statusArea?.bottom ?? mq.padding.top) : 0,
      homeInset: mq.padding.bottom,
    );
  }
}

class _DuoScope extends InheritedWidget {
  const _DuoScope({required this.layout, required super.child});

  final DuoLayout layout;

  @override
  bool updateShouldNotify(_DuoScope old) => old.layout != layout;
}
