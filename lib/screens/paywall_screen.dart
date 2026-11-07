import 'package:silver_suite/core/analytics/event_logger.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:silver_suite/core/constants/iap_ids.dart';
import 'package:silver_suite/core/constants/theme.dart';
import 'package:silver_suite/core/services/iap_service.dart';
import 'package:silver_suite/core/utils/responsive.dart';
import 'package:silver_suite/providers/iap_provider.dart';

/// User-facing copy for every purchase outcome. Kept together so tests and
/// the screen agree on wording.
class PaywallCopy {
  static const purchased = 'Premium is unlocked. Thank you!';
  static const restored = 'Premium restored on this phone.';
  static const pending =
      'Waiting for approval. Premium unlocks as soon as the purchase is '
      'approved.';
  static const canceled = 'Purchase cancelled. You have not been charged.';
  static const error =
      "The purchase didn't go through. You have not been charged. "
      'Please try again.';
  static const storeUnavailable =
      "Couldn't open the store. Check your internet connection and try again.";
  static const nothingToRestore =
      'No earlier purchase was found for this store account.';
  static const restoring = 'Checking the store for an earlier purchase…';
  static const priceUnavailable =
      "The price couldn't be loaded. Check your internet connection and try "
      'again.';
}

class PaywallScreen extends ConsumerStatefulWidget {
  /// How long Restore waits for the store to report an earlier purchase.
  final Duration restoreWait;

  const PaywallScreen({
    super.key,
    this.restoreWait = const Duration(seconds: 6),
  });

  @override
  ConsumerState<PaywallScreen> createState() => _PaywallScreenState();
}

enum _Tone { info, good, bad }

class _PaywallScreenState extends ConsumerState<PaywallScreen> {
  String _selected = IapProductIds.premiumLifetime;
  bool _busy = false;
  bool _restoring = false;
  String? _status;
  _Tone _tone = _Tone.info;
  StreamSubscription<PurchaseUpdate>? _sub;
  Completer<bool>? _restoreWaiter;

  @override
  void initState() {
    super.initState();
    EventLogger.log('paywall_view');
    _sub = ref.read(iapServiceProvider).updates.listen(_onUpdate);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _say(String msg, _Tone tone) {
    if (!mounted) return;
    setState(() {
      _status = msg;
      _tone = tone;
    });
  }

  void _onUpdate(PurchaseUpdate u) {
    if (!mounted) return;
    if (u.unlocks) {
      _restoreWaiter?.complete(true);
      _restoreWaiter = null;
    }
    // A restore reports its own result once the wait is over.
    if (_restoring && u.kind == PurchaseUpdateKind.restored) return;
    setState(() => _busy = false);
    switch (u.kind) {
      case PurchaseUpdateKind.purchased:
        EventLogger.log('purchase_success');
        HapticFeedback.mediumImpact();
        _say(PaywallCopy.purchased, _Tone.good);
      case PurchaseUpdateKind.restored:
        _say(PaywallCopy.restored, _Tone.good);
      case PurchaseUpdateKind.pending:
        _say(PaywallCopy.pending, _Tone.info);
      case PurchaseUpdateKind.canceled:
        EventLogger.log('purchase_cancel');
        _say(PaywallCopy.canceled, _Tone.info);
      case PurchaseUpdateKind.error:
        _say(PaywallCopy.error, _Tone.bad);
    }
  }

  IapProduct? _lifetime(List<IapProduct> products) {
    for (final p in products) {
      if (p.id == IapProductIds.premiumLifetime) return p;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final premium = ref.watch(premiumProvider);
    final productsAsync = ref.watch(iapProductsProvider);
    final product = _lifetime(productsAsync.value ?? const []);
    final canBuy = product != null && !_busy && !_restoring;

    return Scaffold(
      body: SafeArea(
        child: ResponsiveContentBox(
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              context.s(20),
              context.s(12),
              context.s(20),
              context.s(40),
            ),
            children: [
              Align(
                alignment: Alignment.topRight,
                child: IconButton(
                  tooltip: 'Close',
                  icon: const Icon(Icons.close, size: 30),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.blue.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'PREMIUM',
                    style: TextStyle(
                      fontSize: 12,
                      letterSpacing: 1.6,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.blue,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                premium.isTrialActive
                    ? 'Your 7-day trial is active.'
                    : 'Unlock Premium forever.',
                style: Theme.of(context).textTheme.displayMedium,
              ),
              const SizedBox(height: 10),
              Text(
                premium.isTrialActive
                    ? '${premium.trialDaysRemaining} day${premium.trialDaysRemaining == 1 ? '' : 's'} left. After that, one payment keeps Premium forever. No subscription.'
                    : 'One payment, no subscription. Keep every medication, contact and note you need.',
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 22),
              if (premium.hasLifetime)
                const _DoneCard(msg: 'Premium is active. Thank you.')
              else if (premium.isTrialActive)
                _DoneCard(
                  msg:
                      'Trial active: ${premium.trialDaysRemaining} day${premium.trialDaysRemaining == 1 ? '' : 's'} left.',
                ),
              if (_status != null) ...[
                _StatusCard(message: _status!, tone: _tone),
                const SizedBox(height: 16),
              ],
              if (!premium.hasLifetime) ...[
                const _PerksList(),
                const SizedBox(height: 18),
                productsAsync.when(
                  data: (products) => product == null
                      ? _PriceUnavailable(onRetry: _retryPrices)
                      : _ProductPicker(
                          products: [product],
                          selected: _selected,
                          onSelect: (id) => setState(() => _selected = id),
                        ),
                  loading: () => const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(
                      child: CircularProgressIndicator(color: AppTheme.blue),
                    ),
                  ),
                  error: (_, _) => _PriceUnavailable(onRetry: _retryPrices),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.blue,
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    onPressed: canBuy ? () => _handleBuy(_selected) : null,
                    child: _busy
                        ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2.4,
                            ),
                          )
                        : Text(
                            product == null
                                ? 'Continue'
                                : 'Continue: ${product.price}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 10),
                Center(
                  child: TextButton(
                    onPressed: _restoring || _busy ? null : _handleRestore,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    child: const Text(
                      'Restore purchases',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const _FinePrint(),
              ] else
                Center(
                  child: TextButton(
                    onPressed: _restoring ? null : _handleRestore,
                    child: const Text(
                      'Restore purchases',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _retryPrices() {
    ref.invalidate(iapProductsProvider);
  }

  Future<void> _handleBuy(String productId) async {
    setState(() {
      _busy = true;
      _status = null;
    });
    HapticFeedback.mediumImpact();
    EventLogger.log('checkout_start');
    final ok = await ref.read(iapServiceProvider).buy(productId);
    if (!mounted) return;
    if (!ok) {
      setState(() => _busy = false);
      _say(PaywallCopy.storeUnavailable, _Tone.bad);
    }
    // Otherwise the store sheet is open; the result arrives via updates.
  }

  Future<void> _handleRestore() async {
    HapticFeedback.selectionClick();
    final waiter = Completer<bool>();
    _restoreWaiter = waiter;
    setState(() => _restoring = true);
    _say(PaywallCopy.restoring, _Tone.info);
    try {
      await ref.read(iapServiceProvider).restore();
    } catch (_) {
      // Reported below as "nothing found" unless the store says otherwise.
    }
    final found = await waiter.future.timeout(
      widget.restoreWait,
      onTimeout: () => false,
    );
    _restoreWaiter = null;
    if (!mounted) return;
    setState(() => _restoring = false);
    final unlocked = found || ref.read(premiumProvider).hasLifetime;
    EventLogger.log(unlocked ? 'restore_found' : 'restore_none');
    _say(
      unlocked ? PaywallCopy.restored : PaywallCopy.nothingToRestore,
      unlocked ? _Tone.good : _Tone.info,
    );
  }
}

class _StatusCard extends StatelessWidget {
  final String message;
  final _Tone tone;
  const _StatusCard({required this.message, required this.tone});

  @override
  Widget build(BuildContext context) {
    final color = switch (tone) {
      _Tone.good => AppTheme.green,
      _Tone.bad => AppTheme.red,
      _Tone.info => AppTheme.blue,
    };
    final icon = switch (tone) {
      _Tone.good => Icons.check_circle_rounded,
      _Tone.bad => Icons.error_outline_rounded,
      _Tone.info => Icons.info_outline_rounded,
    };
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: color.withValues(alpha: 0.5), width: 2),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: Theme.of(
                  context,
                ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PriceUnavailable extends StatelessWidget {
  final VoidCallback onRetry;
  const _PriceUnavailable({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            PaywallCopy.priceUnavailable,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: onRetry,
            style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
            icon: const Icon(Icons.refresh),
            label: const Text('Try again', style: TextStyle(fontSize: 16)),
          ),
        ],
      ),
    );
  }
}

class _PerksList extends StatelessWidget {
  const _PerksList();

  /// Only what the purchase really changes. SOS, reminders, the flashlight,
  /// the magnifier and the calculator stay free for everyone.
  static const _perks = <(IconData, String, String)>[
    (
      Icons.medication_liquid_rounded,
      'Unlimited medications',
      'Each one with its own reminders. The free version keeps 3.',
    ),
    (
      Icons.contacts_rounded,
      'Unlimited contacts',
      'Every family member, doctor and neighbour. The free version keeps 3.',
    ),
    (
      Icons.edit_note_rounded,
      'Unlimited notes',
      'Write as much as you need. The free version keeps 5.',
    ),
    (
      Icons.verified_rounded,
      'Pay once',
      'No subscription. Restore it on the same store account.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final p in _perks)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppTheme.blue.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Icon(p.$1, color: AppTheme.blue, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.$2, style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 2),
                      Text(p.$3, style: Theme.of(context).textTheme.bodyMedium),
                    ],
                  ),
                ),
              ],
            ),
          ),
        Text(
          'Free for everyone: SOS, pill reminders, flashlight, magnifier '
          'and calculator.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    );
  }
}

class _ProductPicker extends StatelessWidget {
  final List<IapProduct> products;
  final String selected;
  final void Function(String) onSelect;
  const _ProductPicker({
    required this.products,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    // Only store-loaded products are shown, so the price is always the
    // store-localized one (no hard-coded fallback price).
    return Column(
      children: [
        for (final p in products)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _ProductTile(
              product: p,
              selected: selected == p.id,
              onTap: () => onSelect(p.id),
            ),
          ),
      ],
    );
  }
}

class _ProductTile extends StatelessWidget {
  final IapProduct product;
  final bool selected;
  final VoidCallback onTap;
  const _ProductTile({
    required this.product,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final badge = product.id == IapProductIds.premiumLifetime
        ? 'PAY ONCE'
        : null;
    return Material(
      color: selected
          ? AppTheme.blue.withValues(alpha: 0.10)
          : (dark ? const Color(0xFF161A22) : AppTheme.surface),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected
                  ? AppTheme.blue
                  : (dark ? const Color(0xFF2A2F3B) : AppTheme.outline),
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? AppTheme.blue : Colors.transparent,
                  border: Border.all(
                    color: selected ? AppTheme.blue : AppTheme.outline,
                    width: 2,
                  ),
                ),
                child: selected
                    ? const Icon(Icons.check, color: Colors.white, size: 18)
                    : null,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Wrap, not Row: at large text the badge moves to its
                    // own line instead of overflowing.
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          product.title,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        if (badge != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.blue,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              badge,
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      product.description,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 6),
                    // Store-localized price, straight from the store.
                    Text(
                      product.price,
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 22,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FinePrint extends StatelessWidget {
  const _FinePrint();
  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Text(
        'Your trial is stored on this device. Premium is a one-time '
        'purchase processed by the App Store or Google Play. Restore anytime '
        'on any device signed in to the same store account.',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12, height: 1.5),
      ),
    );
  }
}

class _DoneCard extends StatelessWidget {
  final String msg;
  const _DoneCard({required this.msg});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: AppTheme.green.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.green.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: const BoxDecoration(
              gradient: AppTheme.greenGradient,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.check, color: Colors.white, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              msg,
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(color: AppTheme.green),
            ),
          ),
        ],
      ),
    );
  }
}
