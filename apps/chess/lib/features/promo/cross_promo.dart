import 'package:flutter/foundation.dart';

/// Наши другие игры. Нарды есть только в RuStore — поэтому их реклама
/// только в Android-сборке (в iOS ссылку открыть некуда).
const String kNardyUrl = 'https://www.rustore.ru/catalog/app/ru.nightdevcraft.nardy';

/// Где показывать Нарды: строка в настройках и карточка стикера «Мат!»
/// (он открывается почти сразу — первой победой матом). Отключить место —
/// убрать его из набора.
enum NardyPromoPlace { settings, sticker }

const Set<NardyPromoPlace> kNardyPromoPlaces = {NardyPromoPlace.settings, NardyPromoPlace.sticker};

const String kNardyStickerId = 'sticker.03_mate';

bool nardyPromoAt(NardyPromoPlace place) =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android && kNardyPromoPlaces.contains(place);
