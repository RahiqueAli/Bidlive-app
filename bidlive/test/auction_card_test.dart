import 'package:bidlive/data/repositories/api_mappers.dart';
import 'package:bidlive/presentation/providers/app_providers.dart';
import 'package:bidlive/presentation/widgets/auction_card.dart';
import 'package:bidlive/presentation/widgets/countdown_timer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('price and time fit below a two-line auction title',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final lot = auctionFromApi({
      'id': 'watch',
      'title': 'Rolex Submariner Date — 2023',
      'category': 'Collectibles',
      'current_bid': 9600,
      'bid_count': 1,
      'end_time': DateTime.now().add(const Duration(days: 19)),
    });
    for (final brightness in Brightness.values) {
      final theme = ThemeData(brightness: brightness);
      for (final size in [
        const Size(154, 308),
        const Size(300, 350),
        const Size(460, 375)
      ]) {
        await tester.pumpWidget(ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              watchlistProvider.overrideWith((ref) async => []),
            ],
            child: MaterialApp(
                theme: theme,
                home: Center(
                    child: SizedBox.fromSize(
                        size: size, child: AuctionCard(auction: lot))))));
        await tester.pumpAndSettle();
        expect(tester.widget<Text>(find.text(r'$9,600')).style?.color,
            theme.colorScheme.primary);
        final card = tester.getRect(find.byType(AuctionCard));
        for (final footer in [
          find.text(r'$9,600'),
          find.byType(CountdownTimer)
        ]) {
          final rect = tester.getRect(footer);
          expect(rect.bottom, lessThanOrEqualTo(card.bottom - 8));
          expect(rect.right, lessThanOrEqualTo(card.right));
        }
        expect(tester.takeException(), isNull);
      }
    }
    await tester.pumpWidget(const SizedBox());
  });
}
