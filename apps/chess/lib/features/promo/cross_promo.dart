import 'package:chess/core/config/app_config.dart';

/// Наши другие игры. Нарды на Android — в RuStore, в сборках Apple — по
/// ссылке App Store (`kNardyAppStoreUrl` в `env.dart`), когда включён
/// `kAppleCrossPromo`; до этого Нард там не видно (см. [Distribution.nardyUrl]).
const String kNardyUrl = 'https://www.rustore.ru/catalog/app/ru.nightdevcraft.nardy';

/// Где показывать Нарды: строка в настройках и карточка стикера «Мат!»
/// (он открывается почти сразу — первой победой матом). Отключить место —
/// убрать его из набора.
enum NardyPromoPlace { settings, sticker }

const Set<NardyPromoPlace> kNardyPromoPlaces = {NardyPromoPlace.settings, NardyPromoPlace.sticker};

const String kNardyStickerId = 'sticker.03_mate';

bool nardyPromoAt(AppConfig config, NardyPromoPlace place) =>
    config.distribution.nardyUrl.isNotEmpty && kNardyPromoPlaces.contains(place);
