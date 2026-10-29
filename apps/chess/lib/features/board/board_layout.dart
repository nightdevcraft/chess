import 'dart:math';

import 'package:chess/features/board/board_geometry.dart';
import 'package:flutter/material.dart';

/// Экран «доска плюс текст»: уроки и задачи.
///
/// Узко (телефон) — доска сверху, текст и кнопки под ней. Размер доски
/// зависит только от экрана, а не от текста: иначе при каждом шаге урока или
/// новом сообщении задачи она прыгала. Длинный текст прокручивается в своей
/// области, и полоса прокрутки видна сразу.
///
/// Широко (планшет, десктоп) — текст и кнопки справа колонкой, доска занимает
/// остальное и ложится горизонтально, если так ей просторнее.
class BoardWithPanel extends StatefulWidget {
  const BoardWithPanel({
    super.key,
    required this.board,
    required this.info,
    required this.actions,
  });

  /// Доска; `horizontal` — повернуть классической горизонтальной доской.
  final Widget Function(bool horizontal) board;

  /// Текст рядом с доской. Получает, лежит ли доска горизонтально: от этого
  /// зависят слова «внизу», «слева» в объяснениях.
  final Widget Function(bool horizontal) info;
  final Widget actions;

  static const double panelWidth = 320;

  /// Минимум под текст на телефоне — пять строк обычного размера в карточке:
  /// 5 × 15 × 1.4 плюс отступы 2 × 16. Меньше — типичный шаг урока уже
  /// прокручивается на пару точек, и низ карточки срезан.
  static const double minInfoHeight = 140;

  /// На низком широком телефоне (внешний экран iPhone Duo, iPhone SE) доска
  /// упирается в высоту: тексту — три-четыре строки, дальше он прокручивается.
  static const double minInfoHeightShort = 100;

  @override
  State<BoardWithPanel> createState() => _BoardWithPanelState();
}

class _BoardWithPanelState extends State<BoardWithPanel> {
  /// Доска переезжает между колонкой и строкой (сложили, раскрыли,
  /// повернули), а не создаётся заново: полёт фишки и бросок продолжаются.
  final _boardKey = GlobalKey(debugLabel: 'board');

  @override
  Widget build(BuildContext context) {
    const minInfoHeight = BoardWithPanel.minInfoHeight;
    const minInfoHeightShort = BoardWithPanel.minInfoHeightShort;
    const panelWidth = BoardWithPanel.panelWidth;
    Widget board(bool horizontal) => KeyedSubtree(key: _boardKey, child: widget.board(horizontal));
    final info = widget.info;
    final actions = widget.actions;
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth < 760) {
          // Высота кнопок — из темы: в «Крупном интерфейсе» они выше.
          final button = Theme.of(context)
                  .filledButtonTheme
                  .style
                  ?.minimumSize
                  ?.resolve(const <WidgetState>{})
                  ?.height ??
              50;
          final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
          // Отступы: 8 над текстом, 12 между текстом и кнопками, 16 снизу.
          final short = box.maxHeight < box.maxWidth * 1.8;
          final below = 8 + (short ? minInfoHeightShort : minInfoHeight) * scale + 12 + button + 16;
          final boardH = max(
            0.0,
            min(BoardGeometry.heightForWidth(box.maxWidth - 16), box.maxHeight - below),
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: boardH,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: board(false),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: _InfoScroll(child: info(false)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: actions,
              ),
            ],
          );
        }
        final boardW = box.maxWidth - panelWidth - 48;
        final horizontal = boardW > box.maxHeight * 1.05;
        return Row(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 8, 20),
                child: board(horizontal),
              ),
            ),
            SizedBox(
              width: panelWidth,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 12, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: _InfoScroll(child: info(horizontal))),
                    const SizedBox(height: 12),
                    actions,
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Область текста фиксированной высоты. Короткий текст растягивает карточку
/// на всю область (она не меняет размер от шага к шагу), длинный —
/// прокручивается, и полоса прокрутки видна всегда, а не только при касании.
class _InfoScroll extends StatefulWidget {
  const _InfoScroll({required this.child});

  final Widget child;

  @override
  State<_InfoScroll> createState() => _InfoScrollState();
}

class _InfoScrollState extends State<_InfoScroll> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) => Scrollbar(
        controller: _scroll,
        thumbVisibility: true,
        child: SingleChildScrollView(
          controller: _scroll,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: IntrinsicHeight(child: widget.child),
          ),
        ),
      ),
    );
  }
}
