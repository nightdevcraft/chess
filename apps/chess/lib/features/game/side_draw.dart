import 'dart:math';

import 'package:chess/app/theme.dart';
import 'package:chess/core/feedback/feedback.dart';
import 'package:chess/features/board/board_theme.dart';
import 'package:chess/features/board/piece_shapes.dart';
import 'package:chess/l10n/l10n.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Жребий: две карточки рубашкой вверх, под одной белая пешка, под другой
/// чёрная. Игрок открывает карточку; белая — играет белыми и ходит первым.
class SideDraw extends ConsumerStatefulWidget {
  const SideDraw({super.key, required this.onDone, this.onBack, this.whiteLeft});

  /// Цвет, который достался игроку.
  final ValueChanged<Side> onDone;
  final VoidCallback? onBack;

  /// Белая под левой карточкой; `null` — случайно. Тесты ставят своё.
  final bool? whiteLeft;

  @override
  ConsumerState<SideDraw> createState() => _SideDrawState();
}

class _SideDrawState extends ConsumerState<SideDraw> {
  late final bool _whiteLeft = widget.whiteLeft ?? Random().nextBool();

  /// Открытая карточка: 0 — левая, 1 — правая.
  int? _picked;

  Side _sideIn(int hand) => (hand == 0) == _whiteLeft ? Side.white : Side.black;

  void _pick(int card) {
    if (_picked != null) return;
    ref.read(gameFeedbackProvider).place();
    setState(() => _picked = card);
  }

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    final l = context.l10n;
    final picked = _picked;
    final mine = picked == null ? null : _sideIn(picked);
    return ColoredBox(
      color: t.background,
      child: Stack(
        children: [
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(l.menuSideRandom, style: display(30, color: t.text)),
                    const SizedBox(height: 8),
                    Text(
                      mine == null ? l.drawPick : (mine == Side.white ? l.drawWhite : l.drawBlack),
                      textAlign: TextAlign.center,
                      style: body(16, color: t.textMuted),
                    ),
                    const SizedBox(height: 28),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final hand in [0, 1]) ...[
                            if (hand == 1) const SizedBox(width: 20),
                            _Card(
                              key: ValueKey('hand$hand'),
                              side: picked == null ? null : _sideIn(hand),
                              chosen: picked == hand,
                              theme: t,
                              label: hand == 0 ? l.drawLeft : l.drawRight,
                              onTap: () => _pick(hand),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),
                    AnimatedOpacity(
                      opacity: mine == null ? 0 : 1,
                      duration: const Duration(milliseconds: 250),
                      child: FilledButton(
                        onPressed: mine == null ? null : () => widget.onDone(mine),
                        style: FilledButton.styleFrom(minimumSize: const Size(200, 52)),
                        child: Text(l.drawPlay),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (widget.onBack != null)
            Positioned(
              left: 8,
              top: 8,
              child: IconButton(
                onPressed: widget.onBack,
                icon: Icon(Icons.arrow_back_rounded, color: t.text),
                tooltip: l.gameToMenu,
              ),
            ),
        ],
      ),
    );
  }
}

/// Карточка рубашкой вверх; после выбора переворачивается и показывает
/// пешку.
class _Card extends StatelessWidget {
  const _Card({
    super.key,
    required this.side,
    required this.chosen,
    required this.theme,
    required this.label,
    required this.onTap,
  });

  /// Пешка под карточкой; `null` — карточка ещё закрыта.
  final Side? side;
  final bool chosen;
  final BoardTheme theme;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = theme;
    final open = side != null;
    return Semantics(
      button: !open,
      label: label,
      child: AnimatedScale(
        scale: open && !chosen ? 0.86 : 1,
        duration: const Duration(milliseconds: 250),
        child: AnimatedOpacity(
          opacity: open && !chosen ? 0.55 : 1,
          duration: const Duration(milliseconds: 250),
          child: GestureDetector(
            onTap: open ? null : onTap,
            child: SizedBox(
              width: 150,
              height: 200,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 420),
                transitionBuilder: _flip,
                layoutBuilder: (current, previous) => Stack(children: [...previous, ?current]),
                child: open
                    ? _Face(
                        key: const ValueKey('face'),
                        color: t.surface,
                        border: chosen ? t.accentText : t.textMuted.withValues(alpha: 0.3),
                        child: PieceIcon(role: Role.pawn, side: side!, theme: t, size: 100),
                      )
                    : _Face(
                        key: const ValueKey('back'),
                        color: t.surface,
                        border: t.textMuted.withValues(alpha: 0.3),
                        child: CustomPaint(painter: _BackPainter(t), size: const Size(150, 200)),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Переворот вокруг вертикальной оси: старая сторона уходит в ребро,
  /// новая выходит из него.
  static Widget _flip(Widget child, Animation<double> a) {
    final isFace = child.key == const ValueKey('face');
    return AnimatedBuilder(
      animation: a,
      child: child,
      builder: (context, child) {
        // Каждая сторона видна свою половину пути: старая доворачивается до
        // ребра, новая выходит из него.
        final v = a.value;
        if (v < 0.5) return const SizedBox.shrink();
        final angle = (1 - v) * pi;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0015)
            ..rotateY(isFace ? angle : -angle),
          child: child,
        );
      },
    );
  }
}

class _Face extends StatelessWidget {
  const _Face({super.key, required this.color, required this.border, required this.child});

  final Color color;
  final Color border;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: 150,
    height: 200,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: border, width: 3),
      boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 12, offset: Offset(0, 6))],
    ),
    alignment: Alignment.center,
    child: child,
  );
}

/// Рубашка карточки: клетки доски в цветах темы и знак вопроса.
class _BackPainter extends CustomPainter {
  const _BackPainter(this.t);

  final BoardTheme t;

  @override
  void paint(Canvas canvas, Size size) {
    final inner = (Offset.zero & size).deflate(10);
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(inner, const Radius.circular(14)));
    const n = 6;
    final cell = inner.width / n;
    final rows = (inner.height / cell).ceil();
    for (var x = 0; x < n; x++) {
      for (var y = 0; y < rows; y++) {
        canvas.drawRect(
          Rect.fromLTWH(inner.left + x * cell, inner.top + y * cell, cell + 0.5, cell + 0.5),
          Paint()..color = (x + y).isEven ? t.squareLight : t.squareDark,
        );
      }
    }
    canvas.restore();
    final c = inner.center;
    canvas.drawCircle(c, 34, Paint()..color = t.surface);
    final tp = TextPainter(
      text: TextSpan(
        text: '?',
        style: display(44, color: t.accentText),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(_BackPainter oldDelegate) => oldDelegate.t != t;
}
