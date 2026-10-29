import 'dart:convert';

import 'package:chess/core/storage/kv_store.dart';
import 'package:chess/features/progress/styles_catalog.dart';
import 'package:chess/l10n/l10n.dart';
import 'package:chess_engine/chess_engine.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Настройки игры: сложность, цвет, темп, тема, предметы коллекции.
final class GameSettings {
  const GameSettings({
    this.level = BotLevel.amateur,
    this.sideChoice = 'random',
    this.speed = 1.0,
    this.autoConfirm = true,
    this.themeId = 'night',
    this.showLastMove = true,
    this.coordinates = true,
    this.piecesId = 'pieces.classic',
    this.trailId = 'trail.none',
    this.winId = 'win.fall',
    this.battleFx = true,
    this.dragAssist = 'lift',
    this.packId = '',
  });

  final BotLevel level;

  /// Цвет игрока против компьютера: `white`, `black` или `random`.
  final String sideChoice;

  /// Цвет новой партии; `null` — случайный.
  Side? get side => switch (sideChoice) {
    'white' => Side.white,
    'black' => Side.black,
    _ => null,
  };

  /// 1, 1.5 или 2.
  final double speed;

  /// Ход передаётся, как только фигура встала. Выключено — кнопка «Готово»,
  /// и до неё ход можно переиграть.
  final bool autoConfirm;
  final String themeId;
  final bool showLastMove;

  /// Буквы и цифры по краю доски.
  final bool coordinates;

  /// Выбранные предметы коллекции поверх доски (id из `kCollection`).
  /// `piecesId` — армия фигур (`pieces.classic` — классические).
  final String piecesId;
  final String trailId;
  final String winId;

  /// Бой при взятии у армий персонажей: схватка над доской.
  final bool battleFx;

  /// Фигура в руке: `loupe` — лупа над пальцем с клеткой под ним,
  /// `lift` — фигура крупно над пальцем, `off` — обычно.
  final String dragAssist;

  /// Последний выбранный набор (`''` — не выбран). Набор «изменён», если
  /// доска, армия, след или победа уже не его.
  final String packId;

  GameSettings copyWith({
    BotLevel? level,
    String? sideChoice,
    double? speed,
    bool? autoConfirm,
    String? themeId,
    bool? showLastMove,
    bool? coordinates,
    String? piecesId,
    String? trailId,
    String? winId,
    bool? battleFx,
    String? dragAssist,
    String? packId,
  }) => GameSettings(
    level: level ?? this.level,
    sideChoice: sideChoice ?? this.sideChoice,
    speed: speed ?? this.speed,
    autoConfirm: autoConfirm ?? this.autoConfirm,
    themeId: themeId ?? this.themeId,
    showLastMove: showLastMove ?? this.showLastMove,
    coordinates: coordinates ?? this.coordinates,
    piecesId: piecesId ?? this.piecesId,
    trailId: trailId ?? this.trailId,
    winId: winId ?? this.winId,
    battleFx: battleFx ?? this.battleFx,
    dragAssist: dragAssist ?? this.dragAssist,
    packId: packId ?? this.packId,
  );

  /// Всё оформление набора [p] разом.
  GameSettings withPack(StylePack p) =>
      copyWith(themeId: p.board, piecesId: p.pieces, trailId: p.trail, winId: p.win, packId: p.id);

  /// Набор [p] выбран и ничего в нём не заменено.
  bool hasPackIntact(StylePack p) =>
      packId == p.id && themeId == p.board && piecesId == p.pieces && trailId == p.trail && winId == p.win;

  Map<String, Object> toJson() => {
    'level': level.name,
    'side': sideChoice,
    'speed': speed,
    'autoConfirm': autoConfirm,
    'themeId': themeId,
    'showLastMove': showLastMove,
    'coordinates': coordinates,
    'piecesId': piecesId,
    'trailId': trailId,
    'winId': winId,
    'battleFx': battleFx,
    'dragAssist': dragAssist,
    'packId': packId,
  };

  /// Разбор терпим к мусору по каждому полю: одно испорченное значение
  /// не сбрасывает остальные настройки к умолчанию.
  factory GameSettings.fromJson(Map<String, Object?> j) {
    const d = GameSettings();
    T? as<T>(Object? v) => v is T ? v : null;
    final speed = as<num>(j['speed'])?.toDouble() ?? d.speed;
    final side = as<String>(j['side']);
    return GameSettings(
      level: BotLevel.values.asNameMap()[j['level']] ?? d.level,
      sideChoice: const ['white', 'black', 'random'].contains(side) ? side! : d.sideChoice,
      speed: const [1.0, 1.5, 2.0].contains(speed) ? speed : d.speed,
      autoConfirm: as<bool>(j['autoConfirm']) ?? d.autoConfirm,
      themeId: as<String>(j['themeId']) ?? d.themeId,
      showLastMove: as<bool>(j['showLastMove']) ?? d.showLastMove,
      coordinates: as<bool>(j['coordinates']) ?? d.coordinates,
      piecesId: as<String>(j['piecesId']) ?? d.piecesId,
      trailId: as<String>(j['trailId']) ?? d.trailId,
      winId: as<String>(j['winId']) ?? d.winId,
      battleFx: as<bool>(j['battleFx']) ?? d.battleFx,
      dragAssist: switch (as<String>(j['dragAssist'])) {
        final v? when kDragAssists.contains(v) => v,
        _ => d.dragAssist,
      },
      packId: as<String>(j['packId']) ?? d.packId,
    );
  }
}

final gameSettingsProvider = NotifierProvider<GameSettingsNotifier, GameSettings>(GameSettingsNotifier.new);

class GameSettingsNotifier extends Notifier<GameSettings> {
  static const _key = 'game.settings';

  @override
  GameSettings build() {
    final raw = ref.watch(kvStoreProvider).get<String>(_key);
    if (raw == null) return const GameSettings();
    try {
      return GameSettings.fromJson((jsonDecode(raw) as Map).cast<String, Object?>());
    } catch (_) {
      return const GameSettings();
    }
  }

  void update(GameSettings Function(GameSettings) change) {
    state = change(state);
    ref.read(kvStoreProvider).put(_key, jsonEncode(state.toJson()));
  }
}

/// Варианты «Фигуры в руке» по порядку переключения.
const List<String> kDragAssists = ['lift', 'loupe', 'off'];

/// Подпись варианта «Фигуры в руке».
String dragAssistName(BuildContext context, String v) => switch (v) {
  'loupe' => context.l10n.settingsDragLoupe,
  'lift' => context.l10n.settingsDragLift,
  _ => context.l10n.settingsDragOff,
};
