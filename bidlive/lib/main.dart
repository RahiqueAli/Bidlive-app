// lib/main.dart

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/services/notification_service.dart';
import 'app/router.dart';
import 'core/theme/app_theme.dart';
import 'presentation/providers/app_providers.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Load only what is needed before the first frame in parallel
  final results = await Future.wait([
    SharedPreferences.getInstance(),
    dotenv.load(fileName: '.env').catchError((_) {}),
  ]);
  final prefs = results[0] as SharedPreferences;

  final stripeKey =
      dotenv.isInitialized ? (dotenv.env['STRIPE_PUBLISHABLE_KEY'] ?? '') : '';
  if (!kIsWeb && stripeKey.isNotEmpty) {
    Stripe.publishableKey = stripeKey;
  }

  runApp(ProviderScope(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
    ],
    child: const BidLiveApp(),
  ));

  // Non-blocking background tasks after the UI is already visible
  if (!kIsWeb) {
    unawaited(NotificationService().init());
  }
}

class BidLiveApp extends ConsumerWidget {
  const BidLiveApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final isDark = ref.watch(themeModeProvider);
    final local = ref.watch(localMarketProvider) != null;

    return MaterialApp.router(
      title: 'BidLive',
      builder: (context, child) {
        if (!local) return child!;
        return Column(children: [
          Material(
              color: context.palette.primaryContainer,
              child: SafeArea(
                  bottom: false,
                  child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Text(
                          'Demo · Live auctions · Your bids and listings stay local',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: context.palette.onPrimaryContainer,
                              fontSize: 12))))),
          Expanded(
              child: MediaQuery.removePadding(
                  context: context, removeTop: true, child: child!)),
        ]);
      },
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
      routerConfig: router,
    );
  }
}
