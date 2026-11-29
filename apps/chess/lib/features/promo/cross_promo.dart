import 'package:chess/core/config/app_config.dart';

/// Наши другие игры. Нарды на Android — в RuStore, в сборках Apple — по
/// ссылке App Store (`kNardyAppStoreUrl` в `env.dart`), когда включён
/// `kAppleCrossPromo`; до этого Нард там не видно (см. [Distribution.nardyUrl]).
const String kNardyUrl = 'https://www.rustore.ru/catalog/app/ru.nightdevcraft.nardy';

/// Где показывать Нарды: карточка стикера «Мат!» (он открывается почти
/// сразу — первой победой матом). Отключить место — убрать его из набора.
/// В настройках Нарды — в разделе «Наши приложения» (только Android, см.
/// `our_apps.dart`).
enum NardyPromoPlace { sticker }

const Set<NardyPromoPlace> kNardyPromoPlaces = {NardyPromoPlace.sticker};

const String kNardyStickerId = 'sticker.03_mate';

bool nardyPromoAt(AppConfig config, NardyPromoPlace place) =>
    config.distribution.nardyUrl.isNotEmpty && kNardyPromoPlaces.contains(place);
