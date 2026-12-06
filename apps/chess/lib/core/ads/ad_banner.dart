import 'dart:async';

import 'package:chess/core/ads/ad_service.dart';
import 'package:chess/core/ads/ad_telemetry.dart';
import 'package:chess/core/ads/yandex_ad_service.dart';
import 'package:chess/core/remote_config/remote_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:yandex_mobileads/mobile_ads.dart';

/// Страница с рекламным слотом и нижним полем прокрутки.
class AdBannerScaffold extends StatefulWidget {
  const AdBannerScaffold({
    super.key,
    required this.placement,
    required this.appBar,
    required this.body,
    required this.bottomInset,
  });

  final String placement;
  final PreferredSizeWidget? appBar;
  final Widget Function(double scrollEnd) body;
  final double bottomInset;

  @override
  State<AdBannerScaffold> createState() => _AdBannerScaffoldState();
}

class _AdBannerScaffoldState extends State<AdBannerScaffold> {
  // Сохраняет состояние списка при пересоздании рекламного слота.
  final _scaffoldKey = GlobalKey();

  @override
  Widget build(BuildContext context) => AdBanner._scaffold(
    placement: widget.placement,
    bottomInset: widget.bottomInset,
    builder: (banner, visible) => Scaffold(
      key: _scaffoldKey,
      appBar: widget.appBar,
      body: widget.body(24.0 + (visible ? 0 : widget.bottomInset)),
      bottomNavigationBar: banner,
    ),
  );
}

/// Баннер внизу списков. Пока реклама не загрузилась, места не занимает.
class AdBanner extends ConsumerWidget {
  const AdBanner({super.key, required this.placement, this.maxHeight = 50})
    : bottomInset = 0,
      _builder = null;

  const AdBanner._scaffold({
    required this.placement,
    required this.bottomInset,
    required Widget Function(Widget? banner, bool visible) builder,
  }) : maxHeight = 50,
       _builder = builder;

  final String placement;
  final int maxHeight;
  final double bottomInset;
  final Widget Function(Widget? banner, bool visible)? _builder;

  Widget _buildSlot(Widget? banner, bool visible) =>
      _builder?.call(banner, visible) ?? banner ?? const SizedBox.shrink();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final service = ref.watch(adServiceProvider);
    final enabled = ref.watch(
      remoteConfigProvider.select((config) => config.bannerEnabled),
    );
    if (!enabled ||
        service is! YandexAdService ||
        !service.isAvailable ||
        service.rewardedOnly) {
      return _buildSlot(null, false);
    }
    // Ограничения панели подходят и для двухколоночной раскладки.
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.floor();
        if (width <= 0) return _buildSlot(null, false);
        return _BannerSlot(
          key: ValueKey((service, width, maxHeight, placement)),
          service: service,
          width: width,
          maxHeight: maxHeight,
          placement: placement,
          bottomInset: bottomInset,
          builder: _buildSlot,
        );
      },
    );
  }
}

class _BannerSlot extends StatefulWidget {
  const _BannerSlot({
    super.key,
    required this.service,
    required this.width,
    required this.maxHeight,
    required this.placement,
    required this.bottomInset,
    required this.builder,
  });

  final YandexAdService service;
  final int width;
  final int maxHeight;
  final String placement;
  final double bottomInset;
  final Widget Function(Widget? banner, bool visible) builder;

  @override
  State<_BannerSlot> createState() => _BannerSlotState();
}

class _BannerSlotState extends State<_BannerSlot> {
  BannerAd? _banner;
  StreamSubscription<BannerAdLoadState>? _loadSub;
  StreamSubscription<BannerAdEvent>? _eventSub;
  bool _loaded = false;
  bool _requested = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  void _record(String stage, {String? reason}) => widget.service.telemetry(
    'banner',
    stage,
    placement: widget.placement,
    reason: reason,
  );

  Future<void> _load() async {
    _record('load_request');
    try {
      await widget.service.ensureInitialized();
      if (!mounted) return;
      final banner = _banner = BannerAd(
        adSize: BannerAdSize.inline(
          width: widget.width,
          maxHeight: widget.maxHeight,
        ),
      );
      _loadSub = banner.loadStateStream.listen((state) {
        if (!mounted) return;
        if (state case BannerAdLoadStateError(:final error)) {
          _record('load_failed', reason: adErrorReason(error));
        } else if (state is BannerAdLoadStateLoaded) {
          _record('loaded');
        }
        setState(() => _loaded = state is BannerAdLoadStateLoaded);
      });
      _eventSub = banner.events.listen((event) {
        if (mounted && event is BannerAdImpressionEvent) _record('impression');
      });
      await banner.load(AdRequest(adUnitId: widget.service.units.banner));
      if (mounted) setState(() => _requested = true);
    } catch (error) {
      if (mounted) _record('load_failed', reason: adErrorReason(error));
    }
  }

  Future<void> _destroy(BannerAd banner) async {
    final telemetry = widget.service.telemetry;
    final placement = widget.placement;
    try {
      await banner.destroy();
    } catch (error) {
      telemetry(
        'banner',
        'cleanup_failed',
        placement: placement,
        reason: adErrorReason(error),
      );
    }
  }

  @override
  void dispose() {
    unawaited(_loadSub?.cancel());
    unawaited(_eventSub?.cancel());
    final banner = _banner;
    if (banner != null) unawaited(_destroy(banner));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final banner = _banner;
    if (!_requested || banner == null) return widget.builder(null, false);
    return widget.builder(
      Offstage(
        offstage: !_loaded,
        child: SafeArea(
          top: false,
          minimum: EdgeInsets.only(bottom: widget.bottomInset),
          child: AdWidget(bannerAd: banner),
        ),
      ),
      _loaded,
    );
  }
}
