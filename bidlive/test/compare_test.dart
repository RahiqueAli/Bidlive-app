import 'dart:async';
import 'package:bidlive/data/repositories/api_mappers.dart';
import 'package:bidlive/domain/entities/auction_entity.dart';
import 'package:bidlive/presentation/providers/app_providers.dart';
import 'package:bidlive/presentation/screens/auction/compare_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Select, compare, reprice and retire live lots', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final stream = StreamController<List<AuctionEntity>>();
    addTearDown(stream.close);
    AuctionEntity lot(String id, int price) => auctionFromApi({
          'id': id,
          'title': id,
          'current_bid': price,
          'end_time': DateTime.now().add(const Duration(days: 3)),
        });
    final a = lot('Atlas', 50), b = lot('Beta', 80), c = lot('Cedar', 90);
    await tester.pumpWidget(ProviderScope(overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      authStateProvider.overrideWith((ref) => Stream.value(null)),
      liveAuctionsProvider('All').overrideWith((ref) => stream.stream),
      watchlistProvider.overrideWith((ref) async => [a]),
    ], child: const MaterialApp(home: CompareScreen())));
    stream.add([a, b, c]);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Watchlist'));
    await tester.pumpAndSettle();
    expect(find.text('Beta'), findsNothing);
    await tester.tap(find.text('Atlas'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All live lots'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Beta'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Compare 2 lots'));
    await tester.pumpAndSettle();
    expect(find.text(r'$55'), findsOneWidget);
    stream.add([lot('Atlas', 60), b, c]);
    await tester.pumpAndSettle();
    expect(find.text(r'$65'), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('Condition'), findsNothing);
    stream.add([b, c]);
    await tester.pumpAndSettle();
    expect(find.textContaining('no longer live'), findsOneWidget);
    expect(find.text('1 / 3 selected'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
