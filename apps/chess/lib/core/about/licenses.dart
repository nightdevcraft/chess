import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Регистрирует тексты лицензий из ассетов (шрифты OFL, звуки CC0) — они
/// появятся на стандартном экране лицензий (`showLicensePage`).
///
/// [licenses]: пакет → путь к тексту лицензии в ассетах.
void registerAssetLicenses(Map<String, String> licenses) {
  LicenseRegistry.addLicense(() async* {
    for (final MapEntry(key: package, value: path) in licenses.entries) {
      try {
        final text = await rootBundle.loadString(path);
        yield LicenseEntryWithLineBreaks([package], text);
      } catch (e) {
        // Нет файла — нет строки в списке, но и не падение. В отладке —
        // ошибка: без строки лицензии нарушаются её условия.
        assert(false, 'нет текста лицензии $path: $e');
      }
    }
  });
}
