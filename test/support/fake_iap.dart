import 'dart:async';

import 'package:silver_suite/core/constants/iap_ids.dart';
import 'package:silver_suite/core/services/iap_service.dart';

/// Scriptable stand-in for the store. Never touches a platform channel.
class FakeIap implements IapService {
  FakeIap({
    this.products = const [],
    this.buyOpensSheet = true,
    this.replayOnInitialize = const [],
    this.restoreReplays = const [],
  });

  /// Products the "store" returns.
  final List<IapProduct> products;

  /// What [buy] returns (false = the store sheet could not open).
  final bool buyOpensSheet;

  /// Updates the store delivers as soon as [initialize] listens, like a
  /// transaction left unfinished by a previous launch.
  final List<PurchaseUpdate> replayOnInitialize;

  /// Updates [restore] delivers.
  final List<PurchaseUpdate> restoreReplays;

  final _updates = StreamController<PurchaseUpdate>.broadcast(sync: true);
  void Function(String productId)? _handler;
  final Set<String> _active = {};
  final List<String> boughtIds = [];
  int restoreCalls = 0;

  static const lifetime = IapProduct(
    id: IapProductIds.premiumLifetime,
    title: 'Premium (Lifetime)',
    description: 'Unlimited medications, contacts and notes.',
    price: '19,99 €',
    rawPrice: 19.99,
    currencyCode: 'EUR',
  );

  @override
  set onPurchaseSuccess(void Function(String productId) handler) {
    _handler = handler;
    for (final id in _active) {
      handler(id);
    }
  }

  @override
  Stream<PurchaseUpdate> get updates => _updates.stream;

  /// Push a store update, as the real purchase stream would.
  void emit(PurchaseUpdate u) {
    if (u.unlocks) {
      _active.add(u.productId);
      _handler?.call(u.productId);
    }
    _updates.add(u);
  }

  @override
  Future<void> initialize() async {
    replayOnInitialize.forEach(emit);
  }

  @override
  Future<List<IapProduct>> loadProducts() async => products;

  @override
  Future<bool> buy(String productId) async {
    boughtIds.add(productId);
    return buyOpensSheet;
  }

  @override
  Future<void> restore() async {
    restoreCalls++;
    restoreReplays.forEach(emit);
  }

  @override
  bool isActive(String productId) => _active.contains(productId);
}
