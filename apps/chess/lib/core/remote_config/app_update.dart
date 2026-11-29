import 'package:chess/core/config/app_config.dart';
import 'package:chess/core/remote_config/remote_config.dart';
import 'package:chess/core/storage/kv_store.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ссылка на карточку в одном магазине из `update.<платформа>.store`.
@immutable
final class StoreLink {
  const StoreLink({this.url = '', this.appId = ''});

  final String url;

  /// Номер приложения в App Store. Только iOS.
  final String appId;
}

/// Раздел `update.<android|ios>` удалённого конфига — формат Шумка:
///
/// ```json
/// "android": {
///   "latest_version": "1.0.0",
///   "latest_build": 1,
///   "min_build": 0,
///   "default_store": "rustore",
///   "store": {
///     "rustore": {"url": "https://www.rustore.ru/catalog/app/…"},
///     "googleplay": {"url": ""}
///   },
///   "notes": {"ru": "", "en": ""}
/// },
/// "ios": {"latest_version": "1.0.0", "latest_build": 1, "min_build": 0,
///         "store": {"appstore": {"app_id": "", "url": ""}}, "notes": {…}}
/// ```
///
/// Разбор терпимый: неизвестные поля пропускаются, отсутствующие и поля не
/// того типа — выключены (число — 0, строка — пусто).
@immutable
final class PlatformUpdate {
  const PlatformUpdate({
    this.latestVersion = '',
    this.latestBuild = 0,
    this.minBuild = 0,
    this.defaultStore = '',
    this.stores = const {},
    this.notes = const {},
  });

  /// Имя версии — только для текста плашки. Сравнение — по сборкам.
  final String latestVersion;
  final int latestBuild;

  /// Минимальная поддерживаемая сборка: ниже — плашка без крестика.
  final int minBuild;

  /// Куда вести, если установщик неизвестен: `rustore`, `googleplay`.
  /// Только Android.
  final String defaultStore;
  final Map<String, StoreLink> stores;

  /// Текст плашки по языкам; пустые строки отброшены.
  final Map<String, String> notes;

  /// Не объект — `null`.
  static PlatformUpdate? fromJson(Object? json) {
    if (json is! Map) return null;
    return PlatformUpdate(
      latestVersion: _string(json['latest_version']),
      latestBuild: _int(json['latest_build']),
      minBuild: _int(json['min_build']),
      defaultStore: _string(json['default_store']),
      stores: {
        for (final e in _asMap(json['store']).entries)
          if (e.key is String && e.value is Map)
            e.key as String: StoreLink(
              url: _string((e.value as Map)['url']),
              appId: _string((e.value as Map)['app_id']),
            ),
      },
      notes: {
        for (final e in _asMap(json['notes']).entries)
          if (e.key is String && e.value is String && (e.value as String).trim().isNotEmpty)
            e.key as String: (e.value as String).trim(),
      },
    );
  }

  /// Текст на языке [languageCode]; нет его — английский, потом русский,
  /// потом любой. Пусто — стандартный текст из локализации.
  String notesFor(String languageCode) {
    for (final code in [languageCode, 'en', 'ru']) {
      final text = notes[code];
      if (text != null) return text;
    }
    return notes.values.firstOrNull ?? '';
  }
}

/// Секция `update` удалённого конфига. Для macOS секции нет: там плашки
/// не бывает.
@immutable
final class AppUpdates {
  const AppUpdates({this.android, this.ios});

  final PlatformUpdate? android;
  final PlatformUpdate? ios;

  static const AppUpdates none = AppUpdates();

  static AppUpdates fromJson(Object? json) {
    if (json is! Map) return none;
    return AppUpdates(android: PlatformUpdate.fromJson(json['android']), ios: PlatformUpdate.fromJson(json['ios']));
  }

  PlatformUpdate? forPlatform(TargetPlatform platform) => switch (platform) {
    TargetPlatform.android => android,
    TargetPlatform.iOS => ios,
    _ => null,
  };
}

enum UpdateUrgency {
  /// Есть сборка новее: плашка с крестиком.
  available,

  /// Сборка ниже `min_build`: плашка без крестика. Ничего не блокируется.
  required,
}

/// Что показать плашкой.
@immutable
final class UpdateStatus {
  const UpdateStatus(this.urgency, this.info);

  final UpdateUrgency urgency;
  final PlatformUpdate info;

  bool get required => urgency == UpdateUrgency.required;

  /// Сравнение по номеру сборки ([build] — `+N` из pubspec). Сборка
  /// неизвестна (0) или раздела нет — `null`.
  static UpdateStatus? evaluate({required PlatformUpdate? info, required int build}) {
    if (info == null || build <= 0) return null;
    if (build < info.minBuild) return UpdateStatus(UpdateUrgency.required, info);
    if (build < info.latestBuild) return UpdateStatus(UpdateUrgency.available, info);
    return null;
  }
}

/// Плашка «Доступно обновление» в главном меню: что показать, или `null`.
final updateBannerProvider = NotifierProvider<UpdateBannerNotifier, UpdateStatus?>(UpdateBannerNotifier.new);

class UpdateBannerNotifier extends Notifier<UpdateStatus?> {
  /// `latest_build`, для которого плашку закрыли крестиком.
  static const dismissedKey = 'core.update.dismissedBuild';

  @override
  UpdateStatus? build() {
    final config = ref.watch(appConfigProvider);
    final platform = defaultTargetPlatform;
    final info = ref.watch(remoteConfigProvider.select((c) => c.update)).forPlatform(platform);
    // Некуда вести (App Store без ссылки и Apple ID) — плашки нет.
    if (platform == TargetPlatform.iOS && appStoreUrlFor(info, config.appStoreId).isEmpty) return null;
    final status = UpdateStatus.evaluate(info: info, build: config.build);
    if (status == null) return null;
    if (!status.required && ref.watch(kvStoreProvider).get<int>(dismissedKey) == status.info.latestBuild) {
      return null;
    }
    return status;
  }

  /// Скрыть «доступно» до следующего `latest_build`. «Устарела» не
  /// закрывается.
  void dismiss() {
    final status = state;
    if (status == null || status.required) return;
    ref.read(kvStoreProvider).put(dismissedKey, status.info.latestBuild);
    state = null;
  }
}

/// Карточка в App Store для плашки: `url` из конфига, иначе по `app_id`,
/// иначе по [appStoreId] сборки. Пусто — вести некуда.
String appStoreUrlFor(PlatformUpdate? info, String appStoreId) {
  final link = info?.stores['appstore'];
  if (link != null && link.url.isNotEmpty) return link.url;
  final id = link != null && link.appId.isNotEmpty ? link.appId : appStoreId.trim();
  return id.isEmpty ? '' : 'https://apps.apple.com/app/id$id';
}

Map<Object?, Object?> _asMap(Object? json) => json is Map ? json : const {};

String _string(Object? json) => json is String ? json.trim() : '';

int _int(Object? json) => switch (json) {
  int() => json,
  double() when json == json.roundToDouble() => json.toInt(),
  _ => 0,
};
