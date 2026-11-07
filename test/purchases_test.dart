import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silver_suite/core/constants/iap_ids.dart';
import 'package:silver_suite/core/constants/theme.dart';
import 'package:silver_suite/core/services/iap_service.dart';
import 'package:silver_suite/core/services/storage_service.dart';
import 'package:silver_suite/providers/iap_provider.dart';
import 'package:silver_suite/providers/storage_provider.dart';
import 'package:silver_suite/screens/paywall_screen.dart';

import 'support/fake_iap.dart';

const _lifetimeId = IapProductIds.premiumLifetime;

Future<StorageService> _storage() async {
  SharedPreferences.setMockInitialValues({});
  return StorageService(await SharedPreferences.getInstance());
}

Future<void> _pumpPaywall(WidgetTester tester, FakeIap iap) async {
  tester.view.physicalSize = const Size(1080, 7200); // 360x2400: whole list built
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  final storage = await _storage();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        storageServiceProvider.overrideWithValue(storage),
        iapServiceProvider.overrideWithValue(iap),
      ],
      child: MaterialApp(
        theme: AppTheme.light(1.0),
        home: const PaywallScreen(restoreWait: Duration(milliseconds: 200)),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _continueButton() => find.ancestor(
  of: find.textContaining('Continue'),
  matching: find.byType(FilledButton),
);

Future<void> _tapContinue(WidgetTester tester) async {
  await tester.ensureVisible(_continueButton());
  await tester.tap(_continueButton());
  await tester.pump();
}

void main() {
  group('launch wiring (B4 race)', () {
    test('a transaction replayed at launch is saved, not dropped', () async {
      final storage = await _storage();
      final iap = FakeIap(
        replayOnInitialize: const [
          PurchaseUpdate(PurchaseUpdateKind.purchased, _lifetimeId),
        ],
      );
      final container = ProviderContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          iapServiceProvider.overrideWithValue(iap),
        ],
      );
      addTearDown(container.dispose);

      await startPurchases(container);

      expect(container.read(premiumProvider).hasLifetime, isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(storage.loadPremium().hasLifetime, isTrue);
    });

    test('a handler attached late still gets purchases that arrived', () async {
      final storage = await _storage();
      final iap = FakeIap(
        replayOnInitialize: const [
          PurchaseUpdate(PurchaseUpdateKind.restored, _lifetimeId),
        ],
      );
      final container = ProviderContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          iapServiceProvider.overrideWithValue(iap),
        ],
      );
      addTearDown(container.dispose);

      await iap.initialize(); // old order: stream first...
      iap.onPurchaseSuccess = (id) => container
          .read(premiumProvider.notifier)
          .activate(id); // ...handler late

      expect(container.read(premiumProvider).hasLifetime, isTrue);
    });
  });

  group('paywall', () {
    testWidgets('shows only the store-localized price', (tester) async {
      await _pumpPaywall(tester, FakeIap(products: const [FakeIap.lifetime]));

      expect(find.text('19,99 €'), findsOneWidget);
      expect(find.text('Continue: 19,99 €'), findsOneWidget);
      expect(find.textContaining(r'$'), findsNothing);
      expect(find.textContaining('29.99'), findsNothing);
    });

    testWidgets('no product from the store: no made-up price, buy disabled', (
      tester,
    ) async {
      await _pumpPaywall(tester, FakeIap());

      expect(find.text(PaywallCopy.priceUnavailable), findsOneWidget);
      expect(find.textContaining(r'$'), findsNothing);
      final button = tester.widget<FilledButton>(_continueButton());
      expect(button.onPressed, isNull);
    });

    for (final (kind, copy) in const [
      (PurchaseUpdateKind.canceled, PaywallCopy.canceled),
      (PurchaseUpdateKind.error, PaywallCopy.error),
      (PurchaseUpdateKind.pending, PaywallCopy.pending),
    ]) {
      testWidgets('tells the user when the purchase is ${kind.name}', (
        tester,
      ) async {
        final iap = FakeIap(products: const [FakeIap.lifetime]);
        await _pumpPaywall(tester, iap);

        await _tapContinue(tester);
        expect(iap.boughtIds, [_lifetimeId]);

        iap.emit(PurchaseUpdate(kind, _lifetimeId, detail: 'store detail'));
        await tester.pumpAndSettle();

        expect(find.text(copy), findsOneWidget);
        // Not unlocked, and the button works again.
        expect(find.text('Premium is active. Thank you.'), findsNothing);
        expect(
          tester.widget<FilledButton>(_continueButton()).onPressed,
          isNotNull,
        );
      });
    }

    testWidgets('a completed purchase unlocks Premium and says so', (
      tester,
    ) async {
      final iap = FakeIap(products: const [FakeIap.lifetime]);
      final storage = await _storage();
      final container = ProviderContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          iapServiceProvider.overrideWithValue(iap),
        ],
      );
      addTearDown(container.dispose);
      await startPurchases(container);
      tester.view.physicalSize = const Size(1080, 7200); // 360x2400: whole list built
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light(1.0),
            home: const PaywallScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await _tapContinue(tester);
      iap.emit(const PurchaseUpdate(PurchaseUpdateKind.purchased, _lifetimeId));
      await tester.pumpAndSettle();

      expect(find.text(PaywallCopy.purchased), findsOneWidget);
      expect(find.text('Premium is active. Thank you.'), findsOneWidget);
      expect(container.read(premiumProvider).hasLifetime, isTrue);
    });

    testWidgets('store sheet cannot open: clear message', (tester) async {
      await _pumpPaywall(
        tester,
        FakeIap(products: const [FakeIap.lifetime], buyOpensSheet: false),
      );
      await _tapContinue(tester);
      await tester.pumpAndSettle();
      expect(find.text(PaywallCopy.storeUnavailable), findsOneWidget);
    });

    testWidgets('restore with nothing to restore says so', (tester) async {
      final iap = FakeIap(products: const [FakeIap.lifetime]);
      await _pumpPaywall(tester, iap);

      await tester.ensureVisible(find.text('Restore purchases'));
      await tester.tap(find.text('Restore purchases'));
      await tester.pump();
      expect(find.text(PaywallCopy.restoring), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(iap.restoreCalls, 1);
      expect(find.text(PaywallCopy.nothingToRestore), findsOneWidget);
    });

    testWidgets('restore that finds the purchase says restored', (
      tester,
    ) async {
      final iap = FakeIap(
        products: const [FakeIap.lifetime],
        restoreReplays: const [
          PurchaseUpdate(PurchaseUpdateKind.restored, _lifetimeId),
        ],
      );
      await _pumpPaywall(tester, iap);

      await tester.ensureVisible(find.text('Restore purchases'));
      await tester.tap(find.text('Restore purchases'));
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.text(PaywallCopy.restored), findsOneWidget);
    });
  });
}
