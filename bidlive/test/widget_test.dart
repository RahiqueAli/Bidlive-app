// This is a basic Flutter widget test.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bidlive/domain/entities/user_entity.dart';
import 'package:bidlive/presentation/providers/app_providers.dart';
import 'package:bidlive/main.dart';

void main() {
  testWidgets('Welcome opens before login and allows returning to start',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    Widget app() => ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authStateProvider
                .overrideWith((ref) => Stream<UserEntity?>.value(null)),
            currentUserProvider
                .overrideWith((ref) => Stream<UserEntity?>.value(null)),
          ],
          child: const BidLiveApp(),
        );
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    void checkTheme(Brightness brightness) {
      final scaffold = find.byType(Scaffold);
      final colors = Theme.of(tester.element(scaffold)).colorScheme;
      expect(colors.brightness, brightness);
      expect(tester.widget<Scaffold>(scaffold).backgroundColor, colors.surface);
    }

    checkTheme(Brightness.light);
    await tester.tap(find.byTooltip('Switch to dark mode'));
    await tester.pumpAndSettle();
    checkTheme(Brightness.dark);
    expect(prefs.getBool('isDarkMode'), isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    checkTheme(Brightness.dark);

    expect(find.text('BidLive'), findsOneWidget);
    expect(find.text('Try Instant Demo'), findsOneWidget);
    await tester.ensureVisible(find.text('Sign in'));
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    checkTheme(Brightness.dark);
    expect(find.text('Welcome back'), findsOneWidget);
    await tester.tap(find.byTooltip('Back to welcome'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Switch to light mode'));
    await tester.tap(find.byTooltip('Switch to light mode'));
    await tester.pumpAndSettle();
    checkTheme(Brightness.light);
    expect(prefs.getBool('isDarkMode'), isFalse);
    expect(find.text('Create account'), findsOneWidget);
  });
}
