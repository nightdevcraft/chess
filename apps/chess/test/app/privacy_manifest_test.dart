import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Корневой манифест приватности iOS: при `NSPrivacyTracking = true` список
/// доменов трекинга не может быть пустым — иначе загрузку в App Store
/// отклоняют (ITMS-91064). Домены — те же, что у AppMetricaAdSupport.
void main() {
  List<String> trackingDomains(String plist) {
    final block = RegExp(r'<key>NSPrivacyTrackingDomains</key>\s*<array>(.*?)</array>', dotAll: true).firstMatch(plist);
    if (block == null) return const [];
    return [for (final m in RegExp(r'<string>([^<]+)</string>').allMatches(block.group(1)!)) m.group(1)!];
  }

  test('отслеживание включено, домены AppMetrica на месте', () {
    final plist = File('ios/Runner/PrivacyInfo.xcprivacy').readAsStringSync();
    expect(RegExp(r'<key>NSPrivacyTracking</key>\s*<true/>').hasMatch(plist), isTrue);
    expect(
      trackingDomains(plist),
      unorderedEquals(['tracking.appmetrica.yandex.net', 'tracking.reserve.appmetrica.yandex.net']),
    );
  });

  test('домены совпадают с манифестом AppMetricaAdSupport (если поды установлены)', () {
    final pods = Directory('ios/Pods/AppMetricaAdSupport');
    if (!pods.existsSync()) return;
    final sdk = pods
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('PrivacyInfo.xcprivacy'))
        .map((f) => trackingDomains(f.readAsStringSync()))
        .firstWhere((d) => d.isNotEmpty, orElse: () => const []);
    final ours = trackingDomains(File('ios/Runner/PrivacyInfo.xcprivacy').readAsStringSync());
    expect(ours, containsAll(sdk));
  });
}
