import 'package:chess/app/theme.dart';
import 'package:chess/app/widgets.dart';
import 'package:chess/core/analytics/analytics.dart';
import 'package:chess/core/config/app_config.dart';
import 'package:chess/core/platform/store_links.dart';
import 'package:chess/core/remote_config/app_update.dart';
import 'package:chess/features/board/board_theme.dart';
import 'package:chess/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// `update_shown` уходит один раз за запуск.
bool _shownSent = false;

/// Плашка «Доступно обновление» в главном меню: текст, «Обновить» и крестик.
/// Сборка ниже `min_build` — «Эта версия устарела», без крестика; играть
/// это не мешает. Нет обновления — пусто; место под неё меню резервирует
/// по [updateBannerProvider].
class UpdateBanner extends ConsumerWidget {
  const UpdateBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(updateBannerProvider);
    if (status == null) return const SizedBox.shrink();
    final update = status.info;
    final params = {'version': update.latestVersion, 'build': '${update.latestBuild}', 'required': '${status.required}'};
    if (!_shownSent) {
      _shownSent = true;
      ref.read(analyticsProvider).send(AnalyticsEvent('update_shown', params));
    }
    final t = BoardThemeScope.of(context);
    final l = context.l10n;
    final ui = uiScaleOf(ref);
    final notes = update.notesFor(Localizations.localeOf(context).languageCode);
    final text = notes.isNotEmpty
        ? notes
        : status.required
        ? l.updateRequired
        : update.latestVersion.isNotEmpty
        ? l.updateAvailableVersion(update.latestVersion)
        : l.updateAvailable;
    return Panel(
      color: t.accentText.withValues(alpha: 0.14),
      padding: EdgeInsets.fromLTRB(16, 12, status.required ? 12 : 4, 12),
      child: Row(
        children: [
          Icon(
            status.required ? Icons.warning_amber_rounded : Icons.system_update_rounded,
            color: t.accentText,
            size: ui.icon,
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: body(ui.text, weight: 700, color: t.text))),
          const SizedBox(width: 8),
          TextButton(
            onPressed: () {
              ref.read(analyticsProvider).send(AnalyticsEvent('update_click', params));
              final config = ref.read(appConfigProvider);
              ref.read(storeLinksProvider).openUpdate(update, package: config.packageName, appStoreId: config.appStoreId);
            },
            child: Text(l.updateAction),
          ),
          if (!status.required)
            IconButton(
              onPressed: () => ref.read(updateBannerProvider.notifier).dismiss(),
              icon: Icon(Icons.close_rounded, size: ui.icon - 4, color: t.textMuted),
              tooltip: l.updateDismiss,
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            ),
        ],
      ),
    );
  }
}
