import 'package:chess/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';

export 'package:chess/l10n/app_localizations.dart';

/// Языки приложения. Русский — основной: все тексты пишутся сначала на нём.
const List<Locale> kAppLocales = [Locale('ru'), Locale('en')];

/// Языки, для которых по системе выбирается русский: у носителей этих языков
/// русский интерфейс обычно понятнее английского.
const Set<String> kRussianFallback = {'ru', 'be', 'kk', 'ky'};

/// Язык по настройке и системе: `system` — русский для [kRussianFallback],
/// иначе английский.
Locale resolveAppLocale(String setting, List<Locale>? system) {
  if (setting == 'ru' || setting == 'en') return Locale(setting);
  for (final l in system ?? const <Locale>[]) {
    if (kRussianFallback.contains(l.languageCode)) return const Locale('ru');
    if (l.languageCode == 'en') return const Locale('en');
  }
  return const Locale('en');
}

extension L10nContext on BuildContext {
  /// Строки интерфейса: `context.l10n.playTitle`.
  AppLocalizations get l10n => AppLocalizations.of(this);

  /// `ru` или `en` — для двуязычного контента ([Tr]).
  String get lang => Localizations.localeOf(this).languageCode == 'en' ? 'en' : 'ru';
}

/// Двуязычный текст для контента-данных: уроки, правила, советы, достижения,
/// названия стилей. Интерфейсные строки — в ARB (`lib/l10n/app_*.arb`), а
/// длинные тексты удобнее держать парой рядом друг с другом.
@immutable
final class Tr {
  const Tr(this.ru, this.en);

  final String ru;
  final String en;

  String of(BuildContext context) => context.lang == 'en' ? en : ru;

  String get(String lang) => lang == 'en' ? en : ru;

  @override
  bool operator ==(Object other) => other is Tr && other.ru == ru && other.en == en;

  @override
  int get hashCode => Object.hash(ru, en);

  @override
  String toString() => ru;
}
