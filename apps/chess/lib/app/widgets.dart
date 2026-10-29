import 'package:chess/app/theme.dart';
import 'package:chess/core/settings/core_settings.dart';
import 'package:chess/features/board/board_texture.dart';
import 'package:chess/features/board/board_theme.dart';
import 'package:chess/features/board/piece_shapes.dart';
import 'package:chess_engine/chess_engine.dart' show Role, Side;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

UiScale uiScaleOf(WidgetRef ref) => UiScale(
      large: ref.watch(coreSettingsProvider.select((s) => s.largeUi)),
    );

/// Заголовок раздела в списках.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
      child: Text(
        text.toUpperCase(),
        style: body(12, weight: 800, color: t.textMuted).copyWith(letterSpacing: 1.2),
      ),
    );
  }
}

/// Карточка на поверхности темы.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding, this.onTap, this.color});

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = BoardThemeScope.of(context);
    return Material(
      color: color ?? t.surface,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding ?? const EdgeInsets.all(16), child: child),
      ),
    );
  }
}

/// Показать тост с тем, что открылось (достижения, стили, подсказки).
void showToast(BuildContext context, String text, {IconData icon = Icons.star_rounded}) {
  final t = BoardThemeScope.of(context);
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        duration: const Duration(milliseconds: 2600),
        content: Row(
          children: [
            Icon(icon, color: t.accentText),
            const SizedBox(width: 12),
            Expanded(child: Text(text)),
          ],
        ),
      ),
    );
}

/// Мини-доска для превью темы и задач.
class ThemeSwatch extends ConsumerWidget {
  const ThemeSwatch({super.key, required this.theme, this.size = 64});

  final BoardTheme theme;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // У текстурной доски — её клетки; пока картинка грузится — цвета темы.
    final tex = theme.texture;
    final t = tex == null || theme.textureImage != null
        ? theme
        : theme.withTexture(ref.watch(boardTextureProvider(tex)).value);
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: SwatchPainter(t)),
    );
  }
}

/// Значок темы — он же иконка приложения (`tool/app_icon_test.dart`):
/// уголок доски 4×4 в цветах темы и белый конь.
class SwatchPainter extends CustomPainter {
  SwatchPainter(this.t);

  final BoardTheme t;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(size.width * 0.18));
    canvas.drawRRect(r, Paint()..color = t.frame.colors.first);
    final inner = r.outerRect.deflate(size.width * 0.08);
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(inner, Radius.circular(size.width * 0.1)));
    final tex = t.textureImage;
    if (tex != null) {
      // Левый верхний угол доски 4×4: a8 светлая, как и у клеток цветами.
      canvas.drawImageRect(
        tex,
        Rect.fromLTWH(0, 0, tex.width / 2, tex.height / 2),
        inner,
        Paint()..filterQuality = FilterQuality.medium,
      );
    } else {
      final cell = inner.width / 4;
      for (var x = 0; x < 4; x++) {
        for (var y = 0; y < 4; y++) {
          canvas.drawRect(
            Rect.fromLTWH(inner.left + x * cell, inner.top + y * cell, cell + 0.5, cell + 0.5),
            Paint()..color = (x + y).isEven ? t.squareLight : t.squareDark,
          );
        }
      }
    }
    canvas.restore();
    paintPiece(
      canvas,
      Rect.fromCenter(center: inner.center, width: inner.width * 0.86, height: inner.height * 0.86),
      Role.knight,
      Side.white,
      PieceColors.of(t, Side.white),
    );
  }

  @override
  bool shouldRepaint(SwatchPainter oldDelegate) => oldDelegate.t != t;
}

/// Текстовый раздел на широком экране: колонка читаемой ширины у верхнего
/// края, а не строки на весь планшет. На телефоне ничего не меняет.
class ReadableWidth extends StatelessWidget {
  const ReadableWidth({super.key, required this.child, this.maxWidth = 720});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: child,
        ),
      );
}

/// Главная кнопка раздела: на телефоне — во всю строку, на планшете —
/// компактная по центру.
class SectionButton extends StatelessWidget {
  const SectionButton({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => MediaQuery.sizeOf(context).width < 760
      ? child
      : Center(child: SizedBox(width: 320, child: child));
}

/// Лист снизу на телефоне, диалог по центру на планшете и десктопе: широкий
/// лист во всю ширину снизу выглядит обрывком телефонного интерфейса.
/// [builder] получает `dialog` — показывается ли содержимое диалогом.
Future<T?> showAdaptiveSheet<T>({
  required BuildContext context,
  required Widget Function(BuildContext context, bool dialog) builder,
  bool dismissible = true,
  bool scrollControlled = false,
}) {
  if (MediaQuery.sizeOf(context).width >= 720) {
    return showDialog<T>(
      context: context,
      useRootNavigator: false,
      barrierDismissible: dismissible,
      builder: (context) {
        final t = BoardThemeScope.of(context);
        return Dialog(
          backgroundColor: t.background,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 480,
              maxHeight: MediaQuery.sizeOf(context).height * 0.85,
            ),
            child: Padding(
              padding: const EdgeInsets.only(top: 20, bottom: 4),
              child: builder(context, true),
            ),
          ),
        );
      },
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    isDismissible: dismissible,
    enableDrag: dismissible,
    isScrollControlled: scrollControlled,
    builder: (context) => builder(context, false),
  );
}
