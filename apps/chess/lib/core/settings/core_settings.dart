import 'package:chess/core/storage/kv_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Настройки, общие для любого приложения NightDevCraft. Игровые настройки
/// (правила, скорость, тема) живут в самом приложении.
final class CoreSettings {
  const CoreSettings({
    this.analyticsEnabled = true,
    this.soundEnabled = true,
    this.hapticsEnabled = true,
    this.reduceMotion = false,
    this.largeUi = false,
    this.locale = 'system',
    this.unlockAll = false,
    this.notifications = true,
  });

  /// Выключенный переключатель не просто глушит отправку — SDK метрики не
  /// поднимается вовсе.
  final bool analyticsEnabled;
  final bool soundEnabled;
  final bool hapticsEnabled;

  /// «Уменьшить движение»: анимации укорачиваются, частицы и тряска выключены.
  /// Системная настройка ОС учитывается отдельно, через `MediaQuery`.
  final bool reduceMotion;

  /// «Крупный интерфейс»: кнопки 56–60, текст 15–17.
  final bool largeUi;

  /// Язык интерфейса: `system`, `ru` или `en`.
  final String locale;

  /// Секрет «для своих» (10 нажатий по версии): всё открыто, подсказки без
  /// счёта, рекламы нет совсем — ни баннера, ни межстраничной, ни роликов.
  final bool unlockAll;

  /// Локальные напоминания (награда дня, турнир, давно не играли).
  final bool notifications;

  CoreSettings copyWith({
    bool? analyticsEnabled,
    bool? soundEnabled,
    bool? hapticsEnabled,
    bool? reduceMotion,
    bool? largeUi,
    String? locale,
    bool? unlockAll,
    bool? notifications,
  }) => CoreSettings(
    analyticsEnabled: analyticsEnabled ?? this.analyticsEnabled,
    soundEnabled: soundEnabled ?? this.soundEnabled,
    hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
    reduceMotion: reduceMotion ?? this.reduceMotion,
    largeUi: largeUi ?? this.largeUi,
    locale: locale ?? this.locale,
    unlockAll: unlockAll ?? this.unlockAll,
    notifications: notifications ?? this.notifications,
  );
}

final coreSettingsProvider = NotifierProvider<CoreSettingsNotifier, CoreSettings>(CoreSettingsNotifier.new);

class CoreSettingsNotifier extends Notifier<CoreSettings> {
  static const _analytics = 'core.analyticsEnabled';
  static const _sound = 'core.soundEnabled';
  static const _haptics = 'core.hapticsEnabled';
  static const _reduceMotion = 'core.reduceMotion';
  static const _largeUi = 'core.largeUi';
  static const _locale = 'core.locale';
  static const _unlockAll = 'core.unlockAll';
  static const _notifications = 'core.notifications';

  late KvStore _kv;

  @override
  CoreSettings build() {
    _kv = ref.watch(kvStoreProvider);
    const d = CoreSettings();
    return CoreSettings(
      analyticsEnabled: _kv.get<bool>(_analytics) ?? d.analyticsEnabled,
      soundEnabled: _kv.get<bool>(_sound) ?? d.soundEnabled,
      hapticsEnabled: _kv.get<bool>(_haptics) ?? d.hapticsEnabled,
      reduceMotion: _kv.get<bool>(_reduceMotion) ?? d.reduceMotion,
      largeUi: _kv.get<bool>(_largeUi) ?? d.largeUi,
      locale: switch (_kv.get<String>(_locale)) {
        final v? when const {'ru', 'en'}.contains(v) => v,
        _ => d.locale,
      },
      unlockAll: _kv.get<bool>(_unlockAll) ?? d.unlockAll,
      notifications: _kv.get<bool>(_notifications) ?? d.notifications,
    );
  }

  void setAnalyticsEnabled(bool v) {
    _kv.put(_analytics, v);
    state = state.copyWith(analyticsEnabled: v);
  }

  void setSoundEnabled(bool v) {
    _kv.put(_sound, v);
    state = state.copyWith(soundEnabled: v);
  }

  void setHapticsEnabled(bool v) {
    _kv.put(_haptics, v);
    state = state.copyWith(hapticsEnabled: v);
  }

  void setReduceMotion(bool v) {
    _kv.put(_reduceMotion, v);
    state = state.copyWith(reduceMotion: v);
  }

  void setLargeUi(bool v) {
    _kv.put(_largeUi, v);
    state = state.copyWith(largeUi: v);
  }

  void setNotifications(bool v) {
    _kv.put(_notifications, v);
    state = state.copyWith(notifications: v);
  }

  void setLocale(String v) {
    _kv.put(_locale, v);
    state = state.copyWith(locale: v);
  }

  /// Переключает секрет и возвращает новое значение.
  bool toggleUnlockAll() {
    final v = !state.unlockAll;
    _kv.put(_unlockAll, v);
    state = state.copyWith(unlockAll: v);
    return v;
  }
}
