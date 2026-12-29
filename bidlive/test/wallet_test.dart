import 'package:bidlive/core/services/local_market.dart';
import 'package:bidlive/data/repositories/api_mappers.dart';
import 'package:bidlive/domain/entities/transaction_entity.dart';
import 'package:bidlive/presentation/providers/app_providers.dart';
import 'package:bidlive/presentation/screens/wallet/payment_method_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('Old balances cannot become spendable and demo cannot credit itself',
      () async {
    expect(userFromApi({'wallet_balance': 10000}).walletBalance, 0);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final feed = Dio();
    final market = LocalMarket(prefs, feed, const Stream.empty());
    addTearDown(market.dispose);
    addTearDown(() => feed.close(force: true));
    for (final path in [
      '/wallet/top-up',
      '/wallet/checkout',
      '/wallet/withdraw'
    ]) {
      await expectLater(market.dio.post(path, data: {'amount': 1000}),
          throwsA(isA<DioException>()));
    }
    expect(userFromApi(LocalMarket.profile(prefs)).walletBalance, 0);
    expect((await market.dio.get('/transactions')).data, isEmpty);
  });

  for (final demo in [false, true]) {
    testWidgets('Balance, history and top-up use the same currency, demo=$demo',
        (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final feed = Dio();
      final market = LocalMarket(prefs, feed, const Stream.empty());

      addTearDown(() => feed.close(force: true));
      final user = userFromApi({'id': 'u', 'verified_balance': demo ? 0 : 25});
      final row = TransactionEntity(
          transactionId: 't',
          userId: 'u',
          type: 'Verified top-up',
          amount: 10,
          date: DateTime.now(),
          status: 'Completed');
      await tester.pumpWidget(ProviderScope(overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        localMarketProvider.overrideWithValue(demo ? market : null),
        currentUserProvider.overrideWith((_) => Stream.value(user)),
        userTransactionsProvider
            .overrideWith((_) => Stream.value(demo ? [] : [row])),
      ], child: const MaterialApp(home: WalletScreen())));
      await tester.pumpAndSettle();
      expect(find.text(demo ? r'$0.00' : r'$25.00'), findsOneWidget);
      await tester.tap(find.text(r'$ USD'));
      await tester.pumpAndSettle();
      expect(find.text(demo ? '₹0.00' : '₹2,100.00'), findsOneWidget);
      if (!demo) expect(find.text('+₹840.00'), findsOneWidget);
      await tester.tap(find.text(demo ? 'Preview top-up' : 'Top up'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('₹840'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
          '840');
      await tester.tap(find.text('₹ INR').last);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
          '10');
      final button = tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, r'Review payment · $10'));
      expect(button.onPressed == null, demo);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      market.dispose();
    });
  }
}
