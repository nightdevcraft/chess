import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce/hive_ce.dart';

/// Ключ-значение для настроек, счётчиков и кэша. Значения — примитивы и
/// строки; сложное хранится JSON-строкой, чтобы не заводить адаптеры Hive.
abstract interface class KvStore {
  T? get<T>(String key);
  Future<void> put(String key, Object value);
  Future<void> delete(String key);
  bool contains(String key);
}

final class HiveKvStore implements KvStore {
  HiveKvStore(this._box);

  final Box<dynamic> _box;

  static Future<HiveKvStore> open(String name) async => HiveKvStore(await Hive.openBox<dynamic>(name));

  @override
  T? get<T>(String key) {
    final v = _box.get(key);
    return v is T ? v : null;
  }

  // Запись не бросает: вызывающие почти всегда не ждут её (настройки,
  // прогресс), и ошибка диска иначе стала бы необработанной. Значение в
  // памяти бокса обновляется сразу, до записи на диск.
  @override
  Future<void> put(String key, Object value) => _guard(_box.put(key, value), 'put $key');

  @override
  Future<void> delete(String key) => _guard(_box.delete(key), 'delete $key');

  static Future<void> _guard(Future<void> f, String what) => f.catchError((Object e, StackTrace s) {
    FlutterError.reportError(
      FlutterErrorDetails(exception: e, stack: s, library: 'chess/kv', context: ErrorDescription(what)),
    );
  });

  @override
  bool contains(String key) => _box.containsKey(key);
}

/// Для тестов и для запуска без диска.
final class MemoryKvStore implements KvStore {
  final Map<String, Object> _data = {};

  @override
  T? get<T>(String key) {
    final v = _data[key];
    return v is T ? v : null;
  }

  @override
  Future<void> put(String key, Object value) async => _data[key] = value;

  @override
  Future<void> delete(String key) async => _data.remove(key);

  @override
  bool contains(String key) => _data.containsKey(key);
}

final kvStoreProvider = Provider<KvStore>((ref) => throw UnimplementedError('kvStoreProvider не переопределён'));
