// Проверка текстов для App Store Connect: длины полей и запрещённые слова.
//
//   cd apps/chess && dart run tool/check_store_texts.dart
//
// Файлы: docs/apple/store/appstore_{ru,en}.txt (iOS), docs/apple/store/macstore_{ru,en}.txt (Mac).
// Разделы — строки `=== имя ===`, строки с `//` в начале — комментарии.
// Код выхода 1, если что-то не так.
import 'dart:convert';
import 'dart:io';

/// Пределы App Store Connect. Ключевые слова — в байтах UTF-8 (кириллица —
/// 2 байта на букву), остальное — в символах.
const limits = {
  'name': 30,
  'subtitle': 30,
  'promo': 170,
  'description': 4000,
  'whatsnew': 4000,
};
const keywordsBytes = 100;

/// Обязательная фраза: игра без денег, без ставок и призов.
const required = {
  'ru': 'игра без денег, без ставок и призов',
  'en': 'game without money, bets or prizes',
};

/// Запрещённое (без учёта регистра). «Выигрыш материала» — шахматный
/// термин, запрещён только денежный выигрыш. Проверяется в тексте, из которого
/// вырезана обязательная фраза: «без ставок» в ней — это и есть суть.
final forbidden = <RegExp>[
  // Азарт и деньги.
  RegExp(r'ставк|ставок|выигрыш (денег|приз)|казино|джекпот|на деньги|азарт', caseSensitive: false),
  RegExp(r'\b(bet|bets|betting|wager|gambl\w*|casino|jackpot|winnings|real money)\b', caseSensitive: false),
  // Чужие названия игр и магазинов.
  RegExp(r'\b(google play|play market|android|rustore|stockfish|lichess|chess\.com)\b', caseSensitive: false),
  RegExp(r'\b(xbox|steam|facebook|vk|вконтакте)\b', caseSensitive: false),
];

/// В Mac-текстах рекламы нет и упоминать её нечего.
final adWords = RegExp(r'реклам|\bads?\b|advert', caseSensitive: false);

Map<String, String> sections(String source) {
  final out = <String, String>{};
  String? current;
  final buf = StringBuffer();
  void flush() {
    if (current != null) out[current] = buf.toString().trim();
    buf.clear();
  }

  for (final line in const LineSplitter().convert(source)) {
    if (line.startsWith('//')) continue;
    final m = RegExp(r'^=== (\w+) ===$').firstMatch(line);
    if (m != null) {
      flush();
      current = m.group(1);
      continue;
    }
    if (current != null) buf.writeln(line);
  }
  flush();
  return out;
}

void main() {
  final problems = <String>[];
  final report = StringBuffer();
  for (final (file, lang, mac) in [
    ('../../docs/apple/store/appstore_ru.txt', 'ru', false),
    ('../../docs/apple/store/appstore_en.txt', 'en', false),
    ('../../docs/apple/store/macstore_ru.txt', 'ru', true),
    ('../../docs/apple/store/macstore_en.txt', 'en', true),
  ]) {
    final f = File(file);
    if (!f.existsSync()) {
      problems.add('$file: нет файла');
      continue;
    }
    final s = sections(f.readAsStringSync());
    final expected = [if (!mac) ...['name', 'subtitle'], 'promo', 'description', 'keywords', 'whatsnew'];
    for (final key in expected) {
      if ((s[key] ?? '').isEmpty) problems.add('$file: пустой раздел $key');
    }
    for (final key in s.keys) {
      if (!expected.contains(key)) problems.add('$file: лишний раздел $key');
    }
    report.writeln(file);
    for (final MapEntry(:key, :value) in s.entries) {
      if (key == 'keywords') {
        final bytes = utf8.encode(value).length;
        report.writeln('  $key: $bytes / $keywordsBytes байт');
        if (bytes > keywordsBytes) problems.add('$file: keywords — $bytes байт, можно $keywordsBytes');
        if (value.contains('\n')) problems.add('$file: keywords — одна строка');
        if (RegExp(r'\s,|,\s').hasMatch(value)) problems.add('$file: keywords — пробелы у запятых');
        final words = value.split(',');
        if (words.any((w) => w.trim().isEmpty)) problems.add('$file: keywords — пустое слово');
        if (words.toSet().length != words.length) problems.add('$file: keywords — повтор');
        continue;
      }
      final n = value.runes.length;
      final limit = limits[key]!;
      report.writeln('  $key: $n / $limit');
      if (n > limit) problems.add('$file: $key — $n символов, можно $limit');
    }
    final all = s.values.join('\n');
    final req = required[lang]!;
    if (!(s['description'] ?? '').toLowerCase().contains(req)) {
      problems.add('$file: в описании нет «$req»');
    }
    final checked = all.toLowerCase().replaceAll(req, '');
    for (final r in forbidden) {
      for (final m in r.allMatches(checked)) {
        problems.add('$file: запрещено «${m.group(0)}»');
      }
    }
    if (mac) {
      for (final m in adWords.allMatches(all)) {
        problems.add('$file: в Mac-тексте упоминается реклама: «${m.group(0)}»');
      }
    }
  }
  stdout.write(report);
  if (problems.isEmpty) {
    stdout.writeln('Тексты в порядке.');
    return;
  }
  stderr.writeln('Проблемы:');
  for (final p in problems) {
    stderr.writeln('  - $p');
  }
  exitCode = 1;
}
