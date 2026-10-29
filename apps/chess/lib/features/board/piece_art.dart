import 'dart:ui' as ui;

import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Нарисованная армия фигур: 12 картинок из `assets/armies/<id>/`
/// (`white_king.webp` … `black_pawn.webp`). Классические фигуры рисуются
/// кодом и армией не считаются.
final class PieceArt {
  const PieceArt(this.id, this._images, [this._busts = const {}]);

  final String id;
  final Map<(Side, Role), ui.Image> _images;

  /// Бюсты на постаменте — у армий персонажей: в полный рост на клетке
  /// телефона персонаж мелкий.
  final Map<(Side, Role), ui.Image> _busts;

  /// Картинка для доски: бюст, если он есть, иначе фигура целиком.
  ui.Image? of(Side side, Role role) => _busts[(side, role)] ?? _images[(side, role)];

  /// У бюстов своя тень под постаментом — общую не рисуем.
  bool get hasBusts => _busts.isNotEmpty;

  /// Фигура в полный рост — для боя при взятии и коллекции.
  ui.Image? full(Side side, Role role) => _images[(side, role)];

  /// Путь к картинке фигуры.
  static String asset(String army, Side side, Role role, {bool bust = false}) =>
      'assets/armies/$army/${side.name}_${role.name}${bust ? '_bust' : ''}.webp';
}

/// Армии в сборке. Порядок — как в «Коллекции».
const List<String> kArmyIds = ['staunton', 'marble', 'romans', 'elves'];

/// Армии персонажей: на доске у них бюсты (`*_bust.webp`).
const Set<String> kBustArmyIds = {'romans', 'elves'};

/// Сторона клетки, под которую декодируются картинки: доска на планшете с
/// плотностью 3 — клетка около 330 px; больше не нужно, меньше — мыльно.
const int kArmyDecodeSize = 320;

/// Загрузить и декодировать армию [id]. `null` — нет такой армии или
/// картинки не прочитались (тогда рисуются классические фигуры).
Future<PieceArt?> loadArmy(String id) async {
  if (!kArmyIds.contains(id)) return null;
  try {
    Future<ui.Image> decode(String path) async {
      final data = await rootBundle.load(path);
      final codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(),
        targetWidth: kArmyDecodeSize,
        targetHeight: kArmyDecodeSize,
      );
      return (await codec.getNextFrame()).image;
    }

    final images = <(Side, Role), ui.Image>{};
    final busts = <(Side, Role), ui.Image>{};
    for (final side in Side.values) {
      for (final role in Role.values) {
        images[(side, role)] = await decode(PieceArt.asset(id, side, role));
        if (kBustArmyIds.contains(id)) {
          busts[(side, role)] = await decode(PieceArt.asset(id, side, role, bust: true));
        }
      }
    }
    return PieceArt(id, images, busts);
  } catch (_) {
    return null;
  }
}

/// Фигуры превью армии в «Коллекции»: чёрные ладья, король, конь и белые
/// конь, ферзь, пешка.
const List<(Side, Role)> kArmyPreviewPieces = [
  (Side.black, Role.rook),
  (Side.black, Role.king),
  (Side.black, Role.knight),
  (Side.white, Role.knight),
  (Side.white, Role.queen),
  (Side.white, Role.pawn),
];

/// Превью армии: только [kArmyPreviewPieces], уменьшенные (у армий
/// персонажей — бюсты, как на доске). Шесть маленьких картинок грузятся за
/// миг, а «Коллекция» запускает их загрузку сразу при открытии — во вкладке
/// «Фигуры» армии видны без задержки.
final armyPreviewProvider = FutureProvider.family<PieceArt?, String>((ref, id) async {
  if (!kArmyIds.contains(id)) return null;
  try {
    final images = <(Side, Role), ui.Image>{};
    final bust = kBustArmyIds.contains(id);
    for (final (side, role) in kArmyPreviewPieces) {
      final data = await rootBundle.load(PieceArt.asset(id, side, role, bust: bust));
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List(), targetWidth: 160, targetHeight: 160);
      images[(side, role)] = (await codec.getNextFrame()).image;
    }
    return PieceArt(id, images);
  } catch (_) {
    return null;
  }
});

/// Армия [id], загруженная один раз на всё приложение.
final armyArtProvider = FutureProvider.family<PieceArt?, String>((ref, id) => loadArmy(id));
