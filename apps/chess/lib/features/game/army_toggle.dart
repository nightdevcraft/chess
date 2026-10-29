import 'package:chess/app/theme.dart';
import 'package:chess/features/board/board_theme.dart';
import 'package:chess/features/board/piece_art.dart';
import 'package:chess/features/board/piece_shapes.dart';
import 'package:chess/l10n/l10n.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Кнопка «классические фигуры» у кнопки меню партии: армия персонажей
/// на время показана обычными фигурами и обратно. Видна только при армии
/// персонажей — у классических наборов фигуры и так узнаются.
class ArmyToggle extends ConsumerWidget {
  const ArmyToggle({super.key, this.size = 44, this.filled = true});

  /// Сторона квадрата кнопки.
  final double size;

  /// Подложка цвета панели (кнопки-квадраты); без неё — как IconButton.
  final bool filled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!kBustArmyIds.contains(ref.watch(selectedArmyProvider))) return const SizedBox.shrink();
    final on = ref.watch(classicPeekProvider);
    final t = BoardThemeScope.of(context);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(color: on ? t.accentText : Colors.transparent, width: 2),
    );
    return Tooltip(
      message: context.l10n.gameClassicPieces,
      child: Semantics(
        button: true,
        toggled: on,
        child: Material(
          key: const ValueKey('army-toggle'),
          color: filled || on ? t.surface : Colors.transparent,
          shape: shape,
          child: InkWell(
            customBorder: shape,
            onTap: ref.read(classicPeekProvider.notifier).toggle,
            child: SizedBox.square(
              dimension: size,
              child: Center(
                child: PieceIcon(role: Role.knight, side: Side.white, theme: t.classic, size: size * 0.62),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
