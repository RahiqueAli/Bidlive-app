import 'dart:async';

import 'package:bidlive/core/services/ws_service.dart';
import 'package:bidlive/core/utils/bid_rules.dart';
import 'package:bidlive/data/repositories/public_bids.dart';
import 'package:bidlive/presentation/providers/app_providers.dart';
import 'package:bidlive/presentation/screens/bids/my_bids_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final row = {
    'auction_id': 'watch',
    'title': 'Silver watch',
    'bidder_name': 'Avery',
    'amount': '150.00',
    'created_at': '2026-11-20T16:48:00Z',
    'bidder_id': 'secret-id',
    'email': 'private@example.org',
  };

  test('Currency conversion round-trips bid amounts and tier steps', () {
    for (final currency in AppCurrency.values) {
      for (final amount in [
        0.01,
        17.25,
        120000.0,
        ...BidRules.quickBidOptions(99.99)
      ]) {
        expect(currency.parseUsd(currency.input(amount)),
            closeTo(amount, 0.00001));
      }
      expect(currency.parseUsd('NaN'), isNull);
      expect(currency.parseUsd('-30'), isNull);
    }
    expect(AppCurrency.inr.format(150), '₹12,600');
    expect(AppCurrency.inr.parseUsd('12600'), 150);
    expect(AppCurrency.usd.format(150), r'$150');
  });

  test('Preview ignores old shared and local demo bids and masks contact names',
      () async {
    final dio = Dio();
    addTearDown(() => dio.close(force: true));
    dio.interceptors.add(InterceptorsWrapper(onRequest: (req, handler) {
      expect(req.method, 'GET');
      if (req.path == '/bid-activity') {
        return handler.reject(DioException(
            requestOptions: req,
            response: Response(requestOptions: req, statusCode: 404)));
      }
      handler.resolve(Response(
          requestOptions: req,
          data: req.path == '/auctions'
              ? [
                  {
                    'id': 'watch',
                    'title': 'Silver watch',
                    'status': 'live',
                    'bid_count': 3
                  }
                ]
              : [
                  {...row, 'bidder_id': 'demo-user-bidlive'},
                  {...row, 'bidder_id': 'local-demo'},
                  {...row, 'bidder_name': 'private@example.org'},
                ]));
    }));
    final bids = await loadPublicBids(dio, CancelToken(), allowLegacy: true);
    expect(bids.single.name, 'Bidder');
  });

  testWidgets(
      'Alerts keeps personal and public activity separate and updates live',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final dio = Dio();
    final events = StreamController<WsEvent>.broadcast();
    addTearDown(events.close);
    addTearDown(() => dio.close(force: true));
    var published = false;
    dio.interceptors.add(InterceptorsWrapper(onRequest: (req, handler) {
      expect(req.method, 'GET');
      expect(req.path, '/bid-activity');
      expect(req.headers.containsKey('Authorization'), isFalse);
      handler
          .resolve(Response(requestOptions: req, data: published ? [row] : []));
    }));
    await tester.pumpWidget(ProviderScope(overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      userNotificationsProvider.overrideWith((_) => Stream.value([])),
      currentUserProvider.overrideWith((_) => Stream.value(null)),
      publicFeedProvider.overrideWithValue(dio),
      publicEventsProvider.overrideWithValue(events.stream),
    ], child: const MaterialApp(home: NotificationsScreen())));
    await tester.pumpAndSettle();
    expect(find.text('Mark all read'), findsOneWidget);
    await tester.tap(find.text('Bid activity'));
    await tester.pumpAndSettle();
    expect(find.text('No public bids yet'), findsOneWidget);
    expect(find.text('Mark all read'), findsNothing);
    published = true;
    events.add(WsEvent(event: 'bid_placed'));
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();
    expect(find.text('Silver watch'), findsOneWidget);
    expect(find.text('by Avery'), findsOneWidget);
    expect(find.text('secret-id'), findsNothing);
    expect(find.textContaining('@'), findsNothing);
    expect(find.text(r'$150'), findsOneWidget);
    final scope = ProviderScope.containerOf(
        tester.element(find.byType(NotificationsScreen)),
        listen: false);
    scope.read(currencyProvider.notifier).toggle();
    await tester.pumpAndSettle();
    expect(find.text('₹12,600'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
