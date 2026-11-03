import 'package:chess/core/config/app_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Команды строки меню macOS (`MainMenu.xib` → `AppDelegate.swift` →
/// канал `<prefix>/menu`). Сейчас одна: «Настройки…» (⌘,). На других
/// платформах канал не слушается.
final class AppMenuCommands {
  AppMenuCommands(AppConfig config, {TargetPlatform? platform})
      : _channel = MethodChannel('${config.channelPrefix}/menu'),
        _platform = platform ?? defaultTargetPlatform;

  final MethodChannel _channel;
  final TargetPlatform _platform;

  /// [onSettings] только открывает экран настроек: команда меню ничего не
  /// переключает.
  void listen({required VoidCallback onSettings}) {
    if (_platform != TargetPlatform.macOS) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'openSettings') onSettings();
      return null;
    });
  }

  void dispose() {
    if (_platform == TargetPlatform.macOS) _channel.setMethodCallHandler(null);
  }
}
