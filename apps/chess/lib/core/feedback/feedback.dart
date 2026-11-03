import 'dart:async';

import 'package:chess/core/settings/core_settings.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

/// Звуки интерфейса. Файлы — `assets/sfx/<name>.wav`, синтезированы
/// (`tools/sfx/make_sfx.py`), лицензия CC0.
enum Sfx { dice, pick, place, bearOff, undo, win, lose, tick, unlock, clash, triumph }

/// Звуки армий наборов: удар в бою при взятии и победа — записи CC0
/// (`assets/licenses/sounds.txt`). У остальных армий — общие.
const Map<String, ({Sfx battle, Sfx win})> kArmySounds = {
  'romans': (battle: Sfx.clash, win: Sfx.triumph),
  'elves': (battle: Sfx.clash, win: Sfx.triumph),
};

abstract interface class SoundPlayer {
  Future<void> play(Sfx s);
  Future<void> dispose();
}

final class NoSound implements SoundPlayer {
  const NoSound();

  @override
  Future<void> play(Sfx s) async {}

  @override
  Future<void> dispose() async {}
}

/// По плееру на звук: короткие эффекты не ждут загрузки.
final class AssetSoundPlayer implements SoundPlayer {
  /// Храним загрузку, а не готовый плеер: два быстрых звука подряд не
  /// создадут два плеера (второй раньше терялся и не освобождался).
  final Map<Sfx, Future<AudioPlayer?>> _players = {};

  Future<AudioPlayer?> _player(Sfx s) => _players[s] ??= _load(s);

  Future<AudioPlayer?> _load(Sfx s) async {
    // iOS: аудиосессией плеер не управляет. Её категория — `ambient`, её
    // ставит `AppDelegate.swift`: звуки игры смешиваются с музыкальным
    // приложением, не прерывают и не глушат его и молчат при беззвучном
    // режиме. Иначе just_audio при первом звуке включает категорию `playback`
    // и останавливает чужую музыку. Android и macOS — как было.
    final p = AudioPlayer(handleAudioSessionActivation: defaultTargetPlatform != TargetPlatform.iOS);
    try {
      await p.setAsset('assets/sfx/${s.name}.wav');
      await p.setVolume(0.8);
      return p;
    } catch (_) {
      unawaited(p.dispose());
      // Не загрузился — в следующий раз попробуем снова.
      unawaited(Future<void>.microtask(() => _players.remove(s)));
      return null;
    }
  }

  @override
  Future<void> play(Sfx s) async {
    try {
      final p = await _player(s);
      if (p == null) return;
      await p.seek(Duration.zero);
      await p.play();
    } catch (_) {
      // Звук не повод ронять ход.
    }
  }

  @override
  Future<void> dispose() async {
    final all = _players.values.toList();
    _players.clear();
    for (final f in all) {
      await (await f)?.dispose();
    }
  }
}

final soundPlayerProvider = Provider<SoundPlayer>((ref) {
  final p = AssetSoundPlayer();
  ref.onDispose(p.dispose);
  return p;
});

/// Отклик на действие: звук и вибрация по настройкам.
final class GameFeedback {
  GameFeedback(this._sound, this._settings);

  final SoundPlayer _sound;
  final CoreSettings _settings;

  void _sfx(Sfx s) {
    if (_settings.soundEnabled) _sound.play(s);
  }

  void diceBounce() {
    if (_settings.hapticsEnabled) HapticFeedback.lightImpact();
  }

  void diceRolled() => _sfx(Sfx.dice);

  void pick() {
    _sfx(Sfx.pick);
    if (_settings.hapticsEnabled) HapticFeedback.selectionClick();
  }

  void place() {
    _sfx(Sfx.place);
    if (_settings.hapticsEnabled) HapticFeedback.mediumImpact();
  }

  void bearOff() {
    _sfx(Sfx.bearOff);
    if (_settings.hapticsEnabled) HapticFeedback.heavyImpact();
  }

  void undo() => _sfx(Sfx.undo);

  void tick() => _sfx(Sfx.tick);

  void unlock() => _sfx(Sfx.unlock);

  /// Удар в бою при взятии — звук армии [army].
  void battle(String army) {
    final s = kArmySounds[army]?.battle;
    if (s != null) _sfx(s);
    if (_settings.hapticsEnabled) HapticFeedback.heavyImpact();
  }

  /// Победа; у армий наборов — свой звук (рог, арфа).
  Future<void> win({String? army}) async {
    _sfx(kArmySounds[army]?.win ?? Sfx.win);
    if (!_settings.hapticsEnabled) return;
    for (var i = 0; i < 3; i++) {
      await HapticFeedback.mediumImpact();
      await Future<void>.delayed(const Duration(milliseconds: 120));
    }
  }

  void lose() => _sfx(Sfx.lose);
}

final gameFeedbackProvider = Provider<GameFeedback>(
  (ref) => GameFeedback(ref.watch(soundPlayerProvider), ref.watch(coreSettingsProvider)),
);
