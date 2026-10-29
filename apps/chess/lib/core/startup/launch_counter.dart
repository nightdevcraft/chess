import 'package:chess/core/storage/kv_store.dart';

/// Номер текущего запуска, начиная с 1. Нужен рекламе при открытии и
/// онбордингу.
Future<int> countLaunch(KvStore kv) async {
  const key = 'core.launchCount';
  final n = (kv.get<int>(key) ?? 0) + 1;
  await kv.put(key, n);
  return n;
}
