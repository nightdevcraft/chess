import 'dart:async';

import 'package:chess/app/env.dart';
import 'package:chess/app/nav/app_nav.dart';
import 'package:chess/app/nav/app_route.dart';
import 'package:chess/app/widgets.dart';
import 'package:chess/core/analytics/analytics.dart';
import 'package:chess/core/config/app_config.dart';
import 'package:chess/core/notifications/local_notifications.dart';
import 'package:chess/core/platform/external_links.dart';
import 'package:chess/core/remote_config/remote_config.dart';
import 'package:chess/core/settings/core_settings.dart';
import 'package:chess/features/progress/styles_catalog.dart';
import 'package:chess/features/promo/cross_promo.dart';
import 'package:chess/features/reminders/reminders.dart';
import 'package:chess/features/settings/dev_notification_tile.dart';
import 'package:chess/features/settings/game_settings.dart';
import 'package:chess/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ключ строки с версией — по нему тесты находят секрет «для своих».
const Key kSettingsVersionRowKey = ValueKey<String>('settings.versionRow');

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = ref.watch(gameSettingsProvider);
    final c = ref.watch(coreSettingsProvider);
    final gn = ref.read(gameSettingsProvider.notifier);
    final cn = ref.read(coreSettingsProvider.notifier);
    final config = ref.watch(appConfigProvider);
    final links = ref.read(externalLinksProvider);
    final l = context.l10n;
    final game = <Widget>[
      ListTile(
        title: Text(l.settingsAnimationSpeed),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: SegmentedButton<double>(
            segments: const [
              ButtonSegment(value: 1.0, label: Text('1×')),
              ButtonSegment(value: 1.5, label: Text('1.5×')),
              ButtonSegment(value: 2.0, label: Text('2×')),
            ],
            selected: {g.speed},
            showSelectedIcon: false,
            onSelectionChanged: (v) => gn.update((s) => s.copyWith(speed: v.first)),
          ),
        ),
      ),
      SwitchListTile(
        title: Text(l.settingsAutoConfirm),
        subtitle: Text(l.settingsAutoConfirmHint),
        value: g.autoConfirm,
        onChanged: (v) => gn.update((s) => s.copyWith(autoConfirm: v)),
      ),
      SwitchListTile(
        title: Text(l.settingsShowLastMove),
        value: g.showLastMove,
        onChanged: (v) => gn.update((s) => s.copyWith(showLastMove: v)),
      ),
      SwitchListTile(
        title: Text(l.settingsCoordinates),
        value: g.coordinates,
        onChanged: (v) => gn.update((s) => s.copyWith(coordinates: v)),
      ),
      ListTile(
        title: Text(l.settingsDragAssist),
        subtitle: Text(l.settingsDragAssistHint),
        trailing: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: g.dragAssist,
            borderRadius: BorderRadius.circular(14),
            items: [for (final v in kDragAssists) DropdownMenuItem(value: v, child: Text(dragAssistName(context, v)))],
            onChanged: (v) {
              if (v != null) gn.update((s) => s.copyWith(dragAssist: v));
            },
          ),
        ),
      ),
      SwitchListTile(
        title: Text(l.settingsBattle),
        subtitle: Text(l.settingsBattleHint),
        value: g.battleFx,
        onChanged: (v) => gn.update((s) => s.copyWith(battleFx: v)),
      ),
    ];
    final rules = <Widget>[
      ListTile(
        title: Text(l.settingsRulesLink),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => navOf(context).push(const RulesRoute()),
      ),
    ];
    final look = <Widget>[
      // Выпадающий список, а не сегменты: «Как в системе» в узкий
      // сегмент не помещалось.
      ListTile(
        title: Text(l.settingsLanguage),
        trailing: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: c.locale,
            borderRadius: BorderRadius.circular(14),
            items: [
              DropdownMenuItem(value: 'system', child: Text(l.settingsLanguageSystem)),
              // Названия языков — на самих языках, не переводятся.
              const DropdownMenuItem(value: 'ru', child: Text('Русский')),
              const DropdownMenuItem(value: 'en', child: Text('English')),
            ],
            onChanged: (v) {
              if (v != null) cn.setLocale(v);
            },
          ),
        ),
      ),
      SwitchListTile(title: Text(l.settingsSound), value: c.soundEnabled, onChanged: cn.setSoundEnabled),
      SwitchListTile(
        title: Text(l.settingsNotifications),
        subtitle: Text(l.settingsNotificationsHint),
        value: c.notifications,
        onChanged: (v) async {
          cn.setNotifications(v);
          if (v) {
            final ok = await ref.read(localNotificationsProvider).requestPermission();
            // Без разрешения переключатель не должен врать «включено».
            if (!ok) cn.setNotifications(false);
            if (!ok && context.mounted) {
              ScaffoldMessenger.maybeOf(context)
                ?..hideCurrentSnackBar()
                ..showSnackBar(SnackBar(content: Text(l.settingsNotificationsDenied)));
            }
          }
          await ref.read(remindersProvider)();
        },
      ),
      // На Mac вибромотора нет — переключатель ничего бы не делал.
      if (config.distribution.id != 'mac')
        SwitchListTile(title: Text(l.settingsHaptics), value: c.hapticsEnabled, onChanged: cn.setHapticsEnabled),
      SwitchListTile(
        title: Text(l.settingsReduceMotion),
        subtitle: Text(l.settingsReduceMotionHint),
        value: c.reduceMotion,
        onChanged: cn.setReduceMotion,
      ),
      SwitchListTile(
        title: Text(l.settingsLargeUi),
        subtitle: Text(l.settingsLargeUiHint),
        value: c.largeUi,
        onChanged: cn.setLargeUi,
      ),
    ];
    final about = <Widget>[
      // На Mac метрики нет вовсе (Distribution: macOS бесплатна, данные не
      // собираются) — переключать нечего.
      if (config.distribution.id != 'mac')
        SwitchListTile(
          title: Text(l.settingsAnalytics),
          subtitle: Text(l.settingsAnalyticsHint),
          value: c.analyticsEnabled,
          onChanged: cn.setAnalyticsEnabled,
        ),
      // На Apple — форма отзыва в App Store; пока id приложения нет, пункта нет.
      if (config.rateUrl.isNotEmpty)
        ListTile(
          title: Text(l.settingsRateApp(config.storeName)),
          trailing: const Icon(Icons.open_in_new_rounded),
          onTap: links.openStorePage,
        ),
      if (nardyPromoAt(config, NardyPromoPlace.settings))
        ListTile(
          leading: const Icon(Icons.casino_rounded),
          title: Text(l.settingsNardy),
          subtitle: Text(config.distribution.store == Store.appStore ? l.settingsNardyHintAppStore : l.settingsNardyHint),
          trailing: const Icon(Icons.open_in_new_rounded),
          onTap: () {
            ref
                .read(analyticsProvider)
                .send(const AnalyticsEvent('cross_promo_click', {'app': 'nardy', 'source': 'settings'}));
            links.open(config.distribution.nardyUrl);
          },
        ),
      ListTile(
        title: Text(l.settingsPrivacyPolicy),
        trailing: const Icon(Icons.open_in_new_rounded),
        onTap: links.openPrivacyPolicy,
      ),
      if (config.supportEmail.isNotEmpty)
        ListTile(
          title: Text(l.settingsWriteUs),
          subtitle: Text(config.supportEmail),
          trailing: const Icon(Icons.mail_outline_rounded),
          onTap: () async {
            final ok = await links.emailSupport(subject: config.version);
            if (ok || !context.mounted) return;
            // Нет почтового приложения — хотя бы адрес в буфер.
            await Clipboard.setData(ClipboardData(text: config.supportEmail));
            if (!context.mounted) return;
            ScaffoldMessenger.maybeOf(context)
              ?..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(content: Text(l.settingsEmailCopied)));
          },
        ),
      // Исходники — условие GPL (Stockfish): ссылка прямо в приложении.
      ListTile(
        title: Text(l.settingsSourceCode),
        subtitle: Text(l.settingsSourceCodeHint),
        trailing: const Icon(Icons.open_in_new_rounded),
        onTap: () => links.open(kSourceCodeUrl),
      ),
      ListTile(
        title: Text(l.settingsLicenses),
        trailing: const Icon(Icons.chevron_right_rounded),
        // Шрифт Onest (OFL) и пакеты — лицензии, зарегистрированные в main.
        onTap: () => showLicensePage(
          context: context,
          applicationName: l.appName,
          applicationVersion: config.version,
          applicationLegalese: '© NightDevCraft. GNU GPL v3.\n$kSourceCodeUrl',
        ),
      ),
      // Секрет «для своих» — только в сборке для RuStore. Константа сборки
      // в условии: в сборках Apple код жеста не попадает в бинарник.
      if (secretUnlockGesture && config.distribution.secretUnlock)
        _VersionRow(version: config.version)
      else
        ListTile(key: kSettingsVersionRowKey, title: Text(l.settingsVersion), trailing: Text(config.version)),
      if (config.allowDemo)
        ListTile(dense: true, leading: const Icon(Icons.science_outlined), title: Text(l.settingsDemoKeys)),
      if (kDevTools) ...const [DevEventTile(), DevNotificationTile(), DevRateTile()],
      ListTile(dense: true, subtitle: Text(l.settingsNoMoney)),
    ];
    final groups = [
      (l.settingsGroupGame, game),
      (l.settingsGroupRules, rules),
      (l.settingsGroupLook, look),
      (l.settingsGroupAbout, about),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(l.settingsTitle), leading: shellLeading(context)),
      body: LayoutBuilder(
        builder: (context, box) {
          if (box.maxWidth < 760) {
            return ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                for (final (title, items) in groups) ...[SectionHeader(title), ...items],
              ],
            );
          }
          // Планшет и десктоп: группы — карточками в две колонки.
          Widget column(List<int> which) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final i in which) ...[
                _Card(title: groups[i].$1, children: groups[i].$2),
                const SizedBox(height: 20),
              ],
            ],
          );
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(28, 8, 28, 24),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Игра и «О приложении» — слева, правила и вид — справа.
                Expanded(child: column(const [0, 3])),
                const SizedBox(width: 20),
                Expanded(child: column(const [1, 2])),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Строка с версией. Секрет «для своих»: 10 нажатий подряд с паузой не больше
/// 2 секунд переключают «всё открыто, без рекламы». Никаких подсказок, что
/// строка нажимается.
class _VersionRow extends ConsumerStatefulWidget {
  const _VersionRow({required this.version});

  final String version;

  @override
  ConsumerState<_VersionRow> createState() => _VersionRowState();
}

class _VersionRowState extends ConsumerState<_VersionRow> {
  static const _taps = 10;
  static const _pause = Duration(seconds: 2);

  int _count = 0;
  Timer? _reset;

  void _onTap() {
    // В релизе — только когда разрешено удалённым конфигом.
    if (!kDevTools && !secretTapsAllowed(ref.read(remoteConfigProvider).app)) return;
    _reset?.cancel();
    _count++;
    if (_count < _taps) {
      // Пауза дольше 2 секунд — счёт начинается заново.
      _reset = Timer(_pause, () => _count = 0);
      return;
    }
    _count = 0;
    _reset = null;
    final on = ref.read(coreSettingsProvider.notifier).toggleUnlockAll();
    final l = context.l10n;
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(on ? l.settingsSecretOn : l.settingsSecretOff)));
  }

  @override
  void dispose() {
    _reset?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    key: kSettingsVersionRowKey,
    behavior: HitTestBehavior.opaque,
    onTap: _onTap,
    child: ListTile(title: Text(context.l10n.settingsVersion), trailing: Text(widget.version)),
  );
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(padding: const EdgeInsets.only(top: 4), child: SectionHeader(title)),
        ...children,
      ],
    ),
  );
}

/// Исходный код приложения (GNU GPL v3).
const kSourceCodeUrl = 'https://github.com/nightdevcraft/chess';
