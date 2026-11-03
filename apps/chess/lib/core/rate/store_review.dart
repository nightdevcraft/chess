import 'package:chess/core/config/app_config.dart';
import 'package:chess/core/platform/apple_services.dart';
import 'package:chess/core/platform/external_links.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_rustore_review/flutter_rustore_review.dart';

/// Форма оценки после победы — сразу, без своего окна перед ней: RuStore
/// просит не задавать вопросов перед своей формой, Apple — не отбирать, кого
/// просить об оценке.
///
/// - Android — форма из SDK RuStore. Если форму показать нельзя (нет RuStore,
///   не вошли, лимит показов), открывается страница игры в магазине.
/// - iOS и macOS — системное окно оценки ([AppleServices.requestReview]).
final class StoreReview {
  StoreReview({
    required this.links,
    required this.method,
    required AppleServices apple,
    Future<void> Function()? sdkReview,
  }) : _apple = apple,
       _sdkReview = sdkReview ?? _rustoreReview;

  final ExternalLinks links;
  final ReviewMethod method;
  final AppleServices _apple;
  final Future<void> Function() _sdkReview;

  static Future<void> _rustoreReview() async {
    await RustoreReviewClient.initialize();
    await RustoreReviewClient.request();
    await RustoreReviewClient.review();
  }

  Future<void> rate() async {
    switch (method) {
      case ReviewMethod.rustore:
        try {
          await _sdkReview();
          return;
        } catch (_) {
          // Ниже — запасной путь через страницу магазина.
        }
        await links.openStorePage();
      case ReviewMethod.storeKit:
        // Покажет ли система окно, она не сообщает; страницу не открываем.
        await _apple.requestReview();
      case ReviewMethod.storePage:
        await links.openStorePage();
    }
  }
}

final storeReviewProvider = Provider<StoreReview>(
  (ref) => StoreReview(
    links: ref.watch(externalLinksProvider),
    method: ref.watch(appConfigProvider).distribution.review,
    apple: ref.watch(appleServicesProvider),
  ),
);
