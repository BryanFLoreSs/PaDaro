import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:padaro/resident_theme.dart';
import 'package:padaro/resident_wallet.dart';
import 'package:padaro/wallet_topup.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<SupabaseClient> _client(WidgetTester tester) async {
  final client = (await tester.runAsync(
    () async => SupabaseClient(
      'https://padaro.example.invalid',
      'sb_publishable_test',
      httpClient: MockClient(
        (request) async => http.Response(
          jsonEncode([]),
          200,
          headers: {'content-type': 'application/json'},
          request: request,
        ),
      ),
    ),
  ))!;
  addTearDown(() => tester.runAsync(client.dispose));
  return client;
}

Future<void> _openSheet(
  WidgetTester tester,
  SupabaseClient client, {
  required num balance,
  required List<bool> results,
  Future<WalletTopUpCheckoutSession> Function(num amountPhp)? createCheckout,
  Future<bool> Function(Uri url)? launchCheckout,
  Future<List<WalletTopUp>> Function()? loadHistory,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: residentTheme(),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async => results.add(
              await showWalletTopUpSheet(
                context,
                client,
                balancePhp: balance,
                createCheckout: createCheckout,
                launchCheckout: launchCheckout,
                loadHistory: loadHistory ?? () async => const [],
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('PadaroWalletCard renders Top up and Withdraw callbacks', (
    tester,
  ) async {
    var toppedUp = false;
    var withdrew = false;
    const summary = ResidentWalletSummary(
      userId: 1,
      xp: 190,
      trustPoints: 19,
      balancePhp: 250,
      level: 2,
      levelTitle: 'Active Sharer',
      discountPercent: 5,
      floorXp: 100,
      nextLevelXp: 350,
      canPublishPaidRentals: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: residentTheme(),
        home: Scaffold(
          body: PadaroWalletCard(
            summary: summary,
            onViewHistory: () {},
            onTopUp: () => toppedUp = true,
            onWithdraw: () => withdrew = true,
          ),
        ),
      ),
    );

    expect(find.text('Top up'), findsOneWidget);
    expect(find.text('Withdraw'), findsOneWidget);
    await tester.tap(find.text('Top up'));
    await tester.tap(find.text('Withdraw'));
    expect(toppedUp, isTrue);
    expect(withdrew, isTrue);
  });

  testWidgets('validates min/max amount and updates field from preset chips', (
    tester,
  ) async {
    final client = await _client(tester);
    final results = <bool>[];
    var checkoutCalls = 0;

    await _openSheet(
      tester,
      client,
      balance: 0,
      results: results,
      createCheckout: (amount) async {
        checkoutCalls++;
        return WalletTopUpCheckoutSession(
          topupId: 1,
          checkoutId: 'cs_1',
          checkoutUrl: 'https://checkout.paymongo.com/cs_1',
          amountPhp: amount,
        );
      },
      launchCheckout: (_) async => true,
    );

    // Preset chip updates the amount field.
    await tester.tap(find.text('₱1000'));
    await tester.pump();
    expect(find.text('1000'), findsOneWidget);

    // Below minimum fails validation without calling checkout.
    await tester.enterText(find.byType(TextFormField), '50');
    await tester.tap(find.text('Top up with GCash'));
    await tester.pumpAndSettle();
    expect(find.text('Minimum top-up is ₱100.'), findsOneWidget);
    expect(checkoutCalls, 0);

    // Above maximum fails validation without calling checkout.
    await tester.enterText(find.byType(TextFormField), '50001');
    await tester.tap(find.text('Top up with GCash'));
    await tester.pumpAndSettle();
    expect(find.text('Maximum top-up is ₱50000.'), findsOneWidget);
    expect(checkoutCalls, 0);
  });

  testWidgets(
    'launches PayMongo checkout, shows refresh CTA, and resolves true',
    (tester) async {
      final client = await _client(tester);
      final results = <bool>[];
      num? requestedAmount;
      Uri? launchedUri;

      await _openSheet(
        tester,
        client,
        balance: 0,
        results: results,
        createCheckout: (amount) async {
          requestedAmount = amount;
          return WalletTopUpCheckoutSession(
            topupId: 42,
            checkoutId: 'cs_topup_42',
            checkoutUrl: 'https://checkout.paymongo.com/cs_topup_42',
            amountPhp: amount,
          );
        },
        launchCheckout: (url) async {
          launchedUri = url;
          return true;
        },
        loadHistory: () async => const [
          WalletTopUp(topupId: 42, amountPhp: 500, status: 'pending'),
        ],
      );

      await tester.tap(find.text('Top up with GCash'));
      await tester.pumpAndSettle();

      expect(requestedAmount, 500);
      expect(
        launchedUri.toString(),
        'https://checkout.paymongo.com/cs_topup_42',
      );
      expect(find.text('Done · Refresh balance'), findsOneWidget);
      expect(find.text('Recent top-ups'), findsOneWidget);
      expect(find.text('Awaiting payment'), findsOneWidget);

      await tester.tap(find.text('Done · Refresh balance'));
      await tester.pumpAndSettle();
      expect(results, [true]);
    },
  );

  testWidgets('shows live-region error banner with icon when checkout fails', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    try {
      final client = await _client(tester);
      final results = <bool>[];

      await _openSheet(
        tester,
        client,
        balance: 0,
        results: results,
        createCheckout: (_) async => throw Exception('network error'),
      );

      await tester.tap(find.text('Top up with GCash'));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
      final errorText = find.textContaining('Could not start PayMongo GCash');
      expect(errorText, findsOneWidget);
      final semantics = tester.getSemantics(errorText);
      expect(semantics.flagsCollection.isLiveRegion, isTrue);
    } finally {
      handle.dispose();
    }
  });

  testWidgets('shows browser launch error when launchCheckout returns false', (
    tester,
  ) async {
    final client = await _client(tester);
    final results = <bool>[];

    await _openSheet(
      tester,
      client,
      balance: 0,
      results: results,
      createCheckout: (amount) async => WalletTopUpCheckoutSession(
        topupId: 43,
        checkoutId: 'cs_topup_43',
        checkoutUrl: 'https://checkout.paymongo.com/cs_topup_43',
        amountPhp: amount,
      ),
      launchCheckout: (_) async => false,
    );

    await tester.tap(find.text('Top up with GCash'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Could not open PayMongo GCash checkout'),
      findsOneWidget,
    );
    expect(find.text('Done · Refresh balance'), findsNothing);
  });

  testWidgets(
    'dismissing sheet via Navigator.pop after checkout launch still resolves true',
    (tester) async {
      final client = await _client(tester);
      final results = <bool>[];

      await _openSheet(
        tester,
        client,
        balance: 0,
        results: results,
        createCheckout: (amount) async => WalletTopUpCheckoutSession(
          topupId: 44,
          checkoutId: 'cs_topup_44',
          checkoutUrl: 'https://checkout.paymongo.com/cs_topup_44',
          amountPhp: amount,
        ),
        launchCheckout: (_) async => true,
      );

      await tester.tap(find.text('Top up with GCash'));
      await tester.pumpAndSettle();

      Navigator.of(tester.element(find.text('Done · Refresh balance'))).pop();
      await tester.pumpAndSettle();
      expect(results, [true]);
    },
  );
}
