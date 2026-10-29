import 'package:chess/core/config/app_config.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Открыть адрес в системе: браузер, RuStore, почта. Свой канал вместо
/// пакета — на Android это один `Intent` (см. `MainActivity.kt`).
final class ExternalLinks {
  ExternalLinks(this.config) : _channel = MethodChannel('${config.channelPrefix}/links');

  final AppConfig config;
  final MethodChannel _channel;

  /// `false` — открыть нечем (нет браузера, тесты без нативной стороны).
  Future<bool> open(String url) async {
    if (url.isEmpty) return false;
    try {
      return await _channel.invokeMethod<bool>('openUrl', url) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<bool> openPrivacyPolicy() => open(config.privacyPolicyUrl);

  Future<bool> openTermsOfUse() => open(config.termsOfUseUrl);

  /// «Оценить»: страница приложения в RuStore или форма отзыва в App Store.
  Future<bool> openStorePage() => open(config.rateUrl);

  Future<bool> emailSupport({String subject = ''}) {
    if (config.supportEmail.isEmpty) return Future.value(false);
    final uri = Uri(
      scheme: 'mailto',
      path: config.supportEmail,
      query: subject.isEmpty ? null : 'subject=${Uri.encodeComponent('${config.appName}: $subject')}',
    );
    return open(uri.toString());
  }
}

final externalLinksProvider = Provider<ExternalLinks>((ref) => ExternalLinks(ref.watch(appConfigProvider)));
