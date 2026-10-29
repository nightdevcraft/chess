import 'dart:async';
import 'dart:convert';

import 'package:chess/core/storage/kv_store.dart';
import 'package:chess/features/game/match_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Незаконченная партия — одна, в хранилище настроек.
final class KvMatchStore implements MatchStore {
  KvMatchStore(this._kv, {this.key = 'match.current', this.onChanged});

  final KvStore _kv;
  final String key;

  /// Сохранение появилось или пропало — экранам с «Продолжить» пора
  /// обновиться. На каждом ходе не зовётся.
  final void Function()? onChanged;

  @override
  Future<void> save(Map<String, Object?> json) async {
    final had = _kv.get<String>(key) != null;
    await _kv.put(key, jsonEncode(json));
    if (!had) onChanged?.call();
  }

  @override
  Future<void> clear() async {
    final had = _kv.get<String>(key) != null;
    await _kv.delete(key);
    if (had) onChanged?.call();
  }

  /// Сохранённая партия, если её можно продолжить. Битое сохранение или
  /// из более новой версии приложения — `null`, и оно стирается: иначе
  /// меню показывало бы «Продолжить», которое открывает новую партию.
  ///
  /// Проверка проигрывает историю партии, поэтому её итог запоминается для
  /// той же строки — меню зовёт [load] на каждой перестройке.
  Map<String, Object?>? load() {
    final raw = _kv.get<String>(key);
    if (raw == null) return null;
    if (identical(raw, _checkedRaw) || raw == _checkedRaw) return _checked;
    Map<String, Object?>? json;
    try {
      final decoded = (jsonDecode(raw) as Map).cast<String, Object?>();
      // Сданная партия, которую не успели стереть: итог уже записан.
      if (decoded['resigned'] == true || decoded['finished'] == true) {
        _checkedRaw = raw;
        _checked = null;
        unawaited(clear());
        return null;
      }
      final probe = MatchController.resume(decoded, wait: (_) async {});
      if (probe != null) json = decoded;
      probe?.dispose();
    } catch (_) {
      json = null;
    }
    _checkedRaw = raw;
    _checked = json;
    if (json == null) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: StateError('Сохранение $key не читается — стёрто'), library: 'chess/save'),
      );
      unawaited(clear());
    }
    return json;
  }

  String? _checkedRaw;
  Map<String, Object?>? _checked;
}

/// Растёт, когда незаконченная партия появилась или закончилась. Разделы
/// живут в своих ветках и не пересоздаются — по нему они узнают, что
/// кнопку «Продолжить» пора показать или убрать.
final savedMatchesTickProvider = NotifierProvider<SavedMatchesTick, int>(SavedMatchesTick.new);

class SavedMatchesTick extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

KvMatchStore _store(Ref ref, String key) => KvMatchStore(
  ref.watch(kvStoreProvider),
  key: key,
  onChanged: () => ref.read(savedMatchesTickProvider.notifier).bump(),
);

final matchStoreProvider = Provider<KvMatchStore>((ref) => _store(ref, 'match.current'));

/// Партия турнира недели хранится отдельно от обычной.
final tournamentMatchStoreProvider = Provider<KvMatchStore>((ref) => _store(ref, 'match.tournament'));

/// Партия вдвоём на одном устройстве — своё сохранение.
final duoMatchStoreProvider = Provider<KvMatchStore>((ref) => _store(ref, 'match.duo'));
