import 'package:chess/core/platform/external_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_rustore_review/flutter_rustore_review.dart';

/// Как просить оценку после победы.
enum ReviewMethod {
  /// Форма из SDK RuStore, запасной путь — страница игры.
  rustore,

  /// Только страница игры в магазине.
  storePage,
}

/// Форма оценки после победы — сразу, без своего окна перед ней: RuStore
/// просит не задавать вопросов перед своей формой, Apple — не отбирать, кого
/// просить об оценке.
///
/// Android — форма из SDK RuStore. Если форму показать нельзя (нет RuStore,
/// не вошли, лимит показов), открывается страница игры в магазине.
final class StoreReview {
  StoreReview({required this.links, required this.method, Future<void> Function()? sdkReview})
    : _sdkReview = sdkReview ?? _rustoreReview;

  final ExternalLinks links;
  final ReviewMethod method;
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
      case ReviewMethod.storePage:
        await links.openStorePage();
    }
  }
}

final storeReviewProvider = Provider<StoreReview>(
  (ref) => StoreReview(
    links: ref.watch(externalLinksProvider),
    method: !kIsWeb && defaultTargetPlatform == TargetPlatform.android ? ReviewMethod.rustore : ReviewMethod.storePage,
  ),
);
