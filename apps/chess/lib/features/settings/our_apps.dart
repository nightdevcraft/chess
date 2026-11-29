import 'dart:async';

import 'package:chess/core/analytics/analytics.dart';
import 'package:chess/core/platform/external_links.dart';
import 'package:chess/core/platform/store_links.dart';
import 'package:chess/l10n/l10n.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Другое приложение NightDevCraft в разделе «Наши приложения».
final class OurApp {
  const OurApp({required this.package, required this.icon, required this.title, required this.about});

  /// Пакет на Android: по нему видно, установлено ли приложение, и строится
  /// ссылка на магазин. Новый пакет — и в `<queries>` AndroidManifest.
  final String package;
  final String icon;
  final String Function(AppLocalizations l) title;
  final String Function(AppLocalizations l) about;
}

String _shumok(AppLocalizations l) => l.ourAppsShumok;
String _shumokAbout(AppLocalizations l) => l.ourAppsShumokAbout;
String _nardy(AppLocalizations l) => l.ourAppsNardy;
String _nardyAbout(AppLocalizations l) => l.ourAppsNardyAbout;

const String kShumokPackage = 'ru.nightdevcraft.shumok';
const String kNardyPackage = 'ru.nightdevcraft.nardy';

const List<OurApp> kOurApps = [
  OurApp(package: kShumokPackage, icon: 'assets/promo/shumok.png', title: _shumok, about: _shumokAbout),
  OurApp(package: kNardyPackage, icon: 'assets/promo/nardy.png', title: _nardy, about: _nardyAbout),
];

/// Раздел «Наши приложения» есть только на Android.
bool get hasOurApps => defaultTargetPlatform == TargetPlatform.android;

/// Какие из наших приложений уже стоят. Перечитывается при возврате в
/// приложение (`ChessApp`): могли поставить из магазина, куда мы же и
/// отправили.
final installedOurAppsProvider = FutureProvider<Set<String>>((ref) async {
  if (!hasOurApps) return const {};
  final links = ref.watch(externalLinksProvider);
  return {
    for (final app in kOurApps)
      if (await links.isInstalled(app.package)) app.package,
  };
});

/// Строка приложения: иконка, название, одна строка описания. Установленное
/// приложение открывается, остальные — страницей в магазине, из которого
/// установлены Шахматы.
class OurAppTile extends ConsumerWidget {
  const OurAppTile(this.app, {super.key});

  final OurApp app;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final installed = ref.watch(installedOurAppsProvider.select((v) => v.value?.contains(app.package) ?? false));

    Future<void> onTap() async {
      final opened = installed && await ref.read(externalLinksProvider).launch(app.package);
      ref
          .read(analyticsProvider)
          .send(AnalyticsEvent('promo_click', {'id': app.package, 'action': opened ? 'open' : 'store'}));
      if (!opened) await ref.read(storeLinksProvider).open(app.package);
    }

    return ListTile(
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.asset(app.icon, width: 44, height: 44, fit: BoxFit.cover),
      ),
      title: Text(app.title(l)),
      subtitle: Text(app.about(l), maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: installed
          ? Text(
              l.ourAppsOpen,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(color: Theme.of(context).colorScheme.primary),
            )
          : const Icon(Icons.open_in_new_rounded),
      onTap: () => unawaited(onTap()),
    );
  }
}
