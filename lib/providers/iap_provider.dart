import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:silver_suite/core/models/premium_state.dart';
import 'package:silver_suite/core/services/iap_service.dart';
import 'package:silver_suite/providers/storage_provider.dart';

final iapServiceProvider = Provider<IapService>(
  (ref) =>
      throw UnimplementedError('iapServiceProvider must be overridden in main'),
);

final premiumProvider = NotifierProvider<PremiumNotifier, PremiumState>(
  PremiumNotifier.new,
);

class PremiumNotifier extends Notifier<PremiumState> {
  @override
  PremiumState build() {
    final saved = ref.read(storageServiceProvider).loadPremium();
    if (saved.trialStartedAt != null || saved.hasLifetime) return saved;
    final started = saved.copyWith(trialStartedAt: DateTime.now());
    ref.read(storageServiceProvider).savePremium(started);
    return started;
  }

  Future<void> activate(String productId) async {
    state = state.copyWith(
      activeProductId: productId,
      activatedAt: DateTime.now(),
    );
    await ref.read(storageServiceProvider).savePremium(state);
  }

  Future<void> clear() async {
    state = const PremiumState();
    await ref.read(storageServiceProvider).savePremium(state);
  }
}

final isPremiumProvider = Provider<bool>(
  (ref) => ref.watch(premiumProvider).isPremium,
);

final iapProductsProvider = FutureProvider<List<IapProduct>>(
  (ref) => ref.read(iapServiceProvider).loadProducts(),
);

/// Attach the entitlement handler FIRST, then start listening to the store.
///
/// The store replays unfinished transactions (an interrupted purchase, an
/// Ask-to-Buy approval) the moment the purchase stream is listened to. When
/// the handler was attached a frame later, such a purchase was completed but
/// never saved, so a paying user stayed locked until they tapped Restore.
Future<void> startPurchases(ProviderContainer container) async {
  final iap = container.read(iapServiceProvider);
  iap.onPurchaseSuccess = (productId) {
    container.read(premiumProvider.notifier).activate(productId);
  };
  try {
    await iap.initialize();
  } catch (_) {
    // Never block or crash launch on a store handshake.
  }
}
