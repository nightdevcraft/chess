import 'package:flutter/material.dart';

/// Подсказка прокрутки на главной. Вложенная сетка разделов не управляет маской.
class HomeList extends StatefulWidget {
  const HomeList({super.key, required this.padding, required this.children});

  final EdgeInsets padding;
  final List<Widget> children;

  @override
  State<HomeList> createState() => _HomeListState();
}

class _HomeListState extends State<HomeList> {
  bool _more = false;

  bool _update(int depth, ScrollMetrics metrics) {
    if (depth != 0 || metrics.axis != Axis.vertical) return false;
    final more = metrics.extentAfter > 1;
    if (_more != more) setState(() => _more = more);
    return false;
  }

  @override
  Widget build(BuildContext context) => NotificationListener<ScrollMetricsNotification>(
        onNotification: (n) => _update(n.depth, n.metrics),
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) => _update(n.depth, n.metrics),
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (bounds) => LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.white, _more ? Colors.transparent : Colors.white],
            ).createShader(Rect.fromLTRB(0, bounds.bottom - 56, bounds.right, bounds.bottom)),
            child: ListView(padding: widget.padding, children: widget.children),
          ),
        ),
      );
}
