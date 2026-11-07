import 'iap_service_stub.dart' if (dart.library.io) 'iap_service_mobile.dart';

/// What the store told us about one transaction.
enum PurchaseUpdateKind { purchased, restored, pending, canceled, error }

class PurchaseUpdate {
  final PurchaseUpdateKind kind;
  final String productId;

  /// Store-provided detail for [PurchaseUpdateKind.error]; not user copy.
  final String? detail;

  const PurchaseUpdate(this.kind, this.productId, {this.detail});

  bool get unlocks =>
      kind == PurchaseUpdateKind.purchased ||
      kind == PurchaseUpdateKind.restored;
}

abstract class IapService {
  factory IapService() => createIapService();

  /// Called for every purchased or restored product.
  ///
  /// Set it BEFORE [initialize]: the store replays unfinished transactions
  /// (an interrupted purchase, an Ask-to-Buy approval) as soon as the
  /// purchase stream is listened to. Setting it late replays every product
  /// that is already active, so nothing is lost either way.
  set onPurchaseSuccess(void Function(String productId) handler);

  /// Every store update (including cancel, error and pending) for UI feedback.
  Stream<PurchaseUpdate> get updates;

  Future<void> initialize();

  Future<List<IapProduct>> loadProducts();

  /// Returns false when the store sheet could not be opened at all.
  Future<bool> buy(String productId);

  Future<void> restore();

  bool isActive(String productId);
}

class IapProduct {
  final String id;
  final String title;
  final String description;

  /// Store-localized price string, e.g. "$19.99" or "19,99 €".
  final String price;
  final double rawPrice;
  final String currencyCode;

  const IapProduct({
    required this.id,
    required this.title,
    required this.description,
    required this.price,
    required this.rawPrice,
    required this.currencyCode,
  });
}
