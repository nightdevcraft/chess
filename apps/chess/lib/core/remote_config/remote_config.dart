import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:chess/core/ads/ad_rules.dart';
import 'package:chess/core/config/app_config.dart';
import 'package:chess/core/storage/kv_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Удалённый конфиг: статический JSON в объектном хранилище. Только данные —
/// исполняемый код с сервера не загружается никогда.
///
/// ```json
/// {
///   "version": 1,
///   "ads": {
///     "interstitial": {"minIntervalSec": 210, "firstAfterGames": 1},
///     "banner": true
///   },
///   "app": { ... }   // всё, что относится к конкретной игре
/// }
/// ```
final class RemoteConfig {
  const RemoteConfig({
    this.interstitial = const InterstitialRules(),
    this.bannerEnabled = true,
    this.app = const {},
  });

  final InterstitialRules interstitial;
  final bool bannerEnabled;

  /// Раздел конкретной игры: награды, турниры, новые темы. Разбирает
  /// приложение.
  final Map<String, Object?> app;

  static const RemoteConfig defaults = RemoteConfig();

  /// Разбор терпим к мусору: битое поле — значение по умолчанию, битый
  /// документ целиком — `null`.
  static RemoteConfig? tryParse(String source) {
    try {
      final json = jsonDecode(source);
      if (json is! Map) return null;
      final ads = json['ads'];
      final adsMap = ads is Map ? ads : const <String, Object?>{};
      final app = json['app'];
      return RemoteConfig(
        interstitial: InterstitialRules.fromJson(adsMap['interstitial']),
        bannerEnabled: adsMap['banner'] is bool ? adsMap['banner'] as bool : true,
        app: app is Map ? app.cast<String, Object?>() : const {},
      );
    } on FormatException {
      return null;
    }
  }
}

/// Загрузка конфига: на старте — последний удачный из кэша (или умолчания),
/// свежий скачивается в фоне и применяется сразу, как пришёл.
final class RemoteConfigLoader {
  RemoteConfigLoader({
    required this.url,
    required this.kv,
    this.timeout = const Duration(seconds: 5),
    Future<String> Function(Uri uri, Duration timeout)? fetch,
  }) : _fetch = fetch ?? _httpGet;

  final String url;
  final KvStore kv;
  final Duration timeout;
  final Future<String> Function(Uri uri, Duration timeout) _fetch;

  static const _cacheKey = 'core.remoteConfig.raw';
  static const _maxBytes = 64 * 1024;

  RemoteConfig cached() {
    final raw = kv.get<String>(_cacheKey);
    if (raw == null) return RemoteConfig.defaults;
    return RemoteConfig.tryParse(raw) ?? RemoteConfig.defaults;
  }

  /// `null` — ничего нового: нет адреса, нет сети или прислали мусор.
  Future<RemoteConfig?> refresh() async {
    if (url.isEmpty) return null;
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https') return null;
    try {
      final body = await _fetch(uri, timeout);
      if (body.length > _maxBytes) return null;
      final parsed = RemoteConfig.tryParse(body);
      if (parsed == null) return null;
      await kv.put(_cacheKey, body);
      return parsed;
    } catch (_) {
      return null;
    }
  }

  static Future<String> _httpGet(Uri uri, Duration timeout) async {
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final req = await client.getUrl(uri).timeout(timeout);
      final res = await req.close().timeout(timeout);
      if (res.statusCode != HttpStatus.ok) {
        throw HttpException('HTTP ${res.statusCode}', uri: uri);
      }
      return await res.transform(utf8.decoder).join().timeout(timeout);
    } finally {
      client.close(force: true);
    }
  }
}

final remoteConfigLoaderProvider = Provider<RemoteConfigLoader>(
  (ref) => RemoteConfigLoader(url: ref.watch(appConfigProvider).remoteConfigUrl, kv: ref.watch(kvStoreProvider)),
);

final remoteConfigProvider = NotifierProvider<RemoteConfigNotifier, RemoteConfig>(RemoteConfigNotifier.new);

class RemoteConfigNotifier extends Notifier<RemoteConfig> {
  Future<void> _refreshQueue = Future<void>.value();

  @override
  RemoteConfig build() => ref.watch(remoteConfigLoaderProvider).cached();

  Future<void> refresh() {
    final currentRef = ref;
    // Следующий запрос начнётся после записи в кэш и применения предыдущего.
    final request = _refreshQueue.then((_) async {
      if (!currentRef.mounted) return;
      final fresh = await currentRef.read(remoteConfigLoaderProvider).refresh();
      if (fresh != null && currentRef.mounted) state = fresh;
    });
    _refreshQueue = request.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return request;
  }
}
