import 'dart:async';

import 'package:chess/core/ads/ad_service.dart';
import 'package:chess/core/config/app_config.dart';
import 'package:chess/core/remote_config/remote_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:yandex_mobileads/mobile_ads.dart';

/// Баннер внизу списков (обучение, статистика, задачи): на главной и в
/// партии его нет. Пока реклама не загрузилась — ноль по высоте.
///
/// Высота ограничена [maxHeight]: липкий баннер Яндекса сам выбирает
/// высоту и на планшете бывает под 90 pt, а встроенный не выше заданной.
/// 50 — минимум, который принимает сеть.
class AdBanner extends ConsumerStatefulWidget {
  const AdBanner({super.key, this.maxHeight = 50});

  final int maxHeight;

  @override
  ConsumerState<AdBanner> createState() => _AdBannerState();
}

class _AdBannerState extends ConsumerState<AdBanner> {
  BannerAd? _banner;
  StreamSubscription<BannerAdLoadState>? _sub;
  bool _loaded = false;
  int? _width;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final width = MediaQuery.sizeOf(context).width.floor();
    if (_width == width) return;
    _width = width;
    _create(width);
  }

  void _create(int width) {
    final service = ref.read(adServiceProvider);
    final enabled = ref.read(remoteConfigProvider).bannerEnabled;
    if (!service.isAvailable || !enabled || ref.read(appConfigProvider).rewardedOnly) return;
    _dispose();
    final banner = BannerAd(
      adSize: BannerAdSize.inline(width: width, maxHeight: widget.maxHeight),
    );
    _sub = banner.loadStateStream.listen((state) {
      if (!mounted) return;
      setState(() => _loaded = state is BannerAdLoadStateLoaded);
    });
    _banner = banner;
    _loaded = false;
    unawaited(banner.load(AdRequest(adUnitId: ref.read(appConfigProvider).adUnits.banner)));
  }

  void _dispose() {
    _sub?.cancel();
    _sub = null;
    _banner?.destroy();
    _banner = null;
  }

  @override
  void dispose() {
    _dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final banner = _banner;
    if (banner == null) return const SizedBox.shrink();
    return Offstage(
      offstage: !_loaded,
      child: SafeArea(top: false, child: AdWidget(bannerAd: banner)),
    );
  }
}
