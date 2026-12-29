// lib/presentation/providers/app_providers.dart

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import 'package:dio/dio.dart';
import '../../core/services/api_client.dart';
import '../../core/services/local_market.dart';
import '../../core/services/ws_service.dart';
import '../../core/constants/app_constants.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../../data/repositories/auction_repository_impl.dart';
import '../../data/repositories/user_repository_impl.dart';
import '../../domain/entities/user_entity.dart';
import '../../domain/entities/auction_entity.dart';

// ─── Firebase providers ───────────────────────────────────────────────────────

final firebaseAuthProvider =
    Provider<FirebaseAuth>((_) => FirebaseAuth.instance);
final firestoreProvider =
    Provider<FirebaseFirestore>((_) => FirebaseFirestore.instance);
final firebaseStorageProvider =
    Provider<FirebaseStorage>((_) => FirebaseStorage.instance);
final googleSignInProvider = Provider<GoogleSignIn>((_) => GoogleSignIn());

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError();
});

// ─── Repository providers (Render + Neon API) ───────────────────────────────

final authRepositoryProvider = Provider<AuthRepositoryImpl>((ref) {
  return AuthRepositoryImpl(ref.watch(sharedPreferencesProvider));
});

final publicFeedProvider = Provider<Dio>((ref) {
  final feed = Dio(BaseOptions(
      baseUrl: ApiClient.instance.dio.options.baseUrl,
      connectTimeout: const Duration(seconds: 60),
      receiveTimeout: const Duration(seconds: 60)));
  ref.onDispose(() => feed.close(force: true));
  return feed;
});

final publicEventsProvider = Provider<Stream<WsEvent>>((ref) {
  ref.watch(authStateProvider.select((s) => s.value?.uid));
  if (ref.read(authStateProvider).value?.uid == LocalMarket.uid)
    WsService.instance.connect();
  return WsService.instance.events;
});

final localMarketProvider = Provider<LocalMarket?>((ref) {
  final uid = ref.watch(authStateProvider.select((s) => s.value?.uid));
  if (uid != LocalMarket.uid) return null;
  final market = LocalMarket(ref.watch(sharedPreferencesProvider),
      ref.watch(publicFeedProvider), ref.watch(publicEventsProvider));
  ref.onDispose(market.dispose);
  return market;
});

// Never fall back to the shared API while restoring or ending a session.
final _marketClient = Provider<Dio>((ref) {
  final uid = ref.watch(authStateProvider.select((s) => s.value?.uid));
  if (uid == null) return Dio()..close(force: true);
  if (uid == LocalMarket.uid) return ref.watch(localMarketProvider)!.dio;
  return ApiClient.instance.dio;
});

final auctionRepositoryProvider = Provider<AuctionRepositoryImpl>((ref) {
  final local = ref.watch(localMarketProvider);
  return AuctionRepositoryImpl(
    dio: ref.watch(_marketClient),
    events: local?.events ?? WsService.instance.events,
  );
});

final userRepositoryProvider = Provider<UserRepositoryImpl>((ref) {
  return UserRepositoryImpl(ref.watch(_marketClient));
});

// ─── Auth state ──────────────────────────────────────────────────────────────

final authStateProvider = StreamProvider<UserEntity?>((ref) {
  return ref.watch(authRepositoryProvider).authStateChanges;
});

// This provider yields real-time updates for the current user's document (wallet balance, etc.)
final currentUserProvider = StreamProvider<UserEntity?>((ref) {
  final authUser = ref.watch(authStateProvider).value;
  if (authUser == null) return Stream.value(null);
  return ref.watch(userRepositoryProvider).getUserStream(authUser.uid);
});

// ─── User data streams ───────────────────────────────────────────────────────

final userNotificationsProvider = StreamProvider<List<dynamic>>((ref) {
  final user = ref.watch(currentUserProvider).value;
  if (user == null) return Stream.value([]);
  return ref.watch(userRepositoryProvider).getUserNotifications(user.uid);
});

final userTransactionsProvider = StreamProvider<List<dynamic>>((ref) {
  final user = ref.watch(currentUserProvider).value;
  if (user == null) return Stream.value([]);
  return ref.watch(userRepositoryProvider).getUserTransactions(user.uid);
});

// ─── Theme provider ──────────────────────────────────────────────────────────

final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, bool>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return ThemeModeNotifier(prefs);
});

class ThemeModeNotifier extends StateNotifier<bool> {
  final SharedPreferences _prefs;
  static const _themeKey = 'isDarkMode';

  ThemeModeNotifier(this._prefs) : super(_prefs.getBool(_themeKey) ?? false);

  void toggle() {
    state = !state;
    _prefs.setBool(_themeKey, state);
  }
}

final notificationsEnabledProvider =
    StateNotifierProvider<NotificationsEnabledNotifier, bool>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return NotificationsEnabledNotifier(prefs);
});

enum AppCurrency { usd, inr }

final currencyProvider =
    StateNotifierProvider<CurrencyNotifier, AppCurrency>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return CurrencyNotifier(prefs);
});

class CurrencyNotifier extends StateNotifier<AppCurrency> {
  final SharedPreferences _prefs;
  static const _key = 'preferred_currency';

  CurrencyNotifier(this._prefs)
      : super((_prefs.getString(_key) ?? 'usd') == 'inr'
            ? AppCurrency.inr
            : AppCurrency.usd);

  void toggle() {
    state = state == AppCurrency.usd ? AppCurrency.inr : AppCurrency.usd;
    _prefs.setString(_key, state == AppCurrency.inr ? 'inr' : 'usd');
  }

  void setCurrency(AppCurrency currency) {
    state = currency;
    _prefs.setString(_key, currency == AppCurrency.inr ? 'inr' : 'usd');
  }
}

extension AuctionMoney on AppCurrency {
  double get rate => this == AppCurrency.inr ? AppConstants.usdToInrRate : 1;
  String get symbol => this == AppCurrency.inr ? '₹' : r'$';

  String format(num usd) => formatBidPrice(usd, this);

  // No separators in editable fields. The API and bid rules always use USD.
  String input(num usd) =>
      (usd * rate).toStringAsFixed(2).replaceFirst(RegExp(r'\.00$'), '');

  double? parseUsd(String? text) {
    final value = text?.trim() ?? '';
    if (!RegExp(r'^(?:\d+\.?\d{0,2}|\.\d{1,2})$').hasMatch(value)) return null;
    final entered = double.tryParse(value);
    if (entered == null || !entered.isFinite || entered > 1e9 * rate)
      return null;
    return (entered * 100 / rate).round() / 100;
  }
}

String formatBidPrice(num usdAmount, AppCurrency currency,
    {int? decimalDigits}) {
  final cents = (usdAmount * currency.rate * 100).round();
  return NumberFormat.currency(
    locale: currency == AppCurrency.inr ? 'en_IN' : 'en_US',
    symbol: currency.symbol,
    decimalDigits: decimalDigits ?? (cents % 100 == 0 ? 0 : 2),
  ).format(cents / 100);
}

class NotificationsEnabledNotifier extends StateNotifier<bool> {
  final SharedPreferences _prefs;
  static const _key = 'notificationsEnabled';

  NotificationsEnabledNotifier(this._prefs)
      : super(_prefs.getBool(_key) ?? true);

  void toggle(bool value) {
    state = value;
    _prefs.setBool(_key, value);
  }
}

final watchlistProvider = FutureProvider<List<AuctionEntity>>((ref) async {
  final user = ref.watch(currentUserProvider).value;
  if (user == null) return [];
  final result = await ref.watch(auctionRepositoryProvider).getWatchlist();
  return result.fold((_) => [], (auctions) => auctions);
});

// ─── Auction providers ───────────────────────────────────────────────────────

final selectedCategoryProvider = StateProvider<String>((ref) => 'All');

final liveAuctionsProvider = StreamProvider.autoDispose
    .family<List<AuctionEntity>, String?>((ref, category) {
  return ref
      .watch(auctionRepositoryProvider)
      .getLiveAuctions(category: category == 'All' ? null : category);
});

final auctionDetailProvider =
    StreamProvider.autoDispose.family<AuctionEntity, String>((ref, auctionId) {
  return ref.watch(auctionRepositoryProvider).getAuctionById(auctionId);
});

final auctionBidsProvider =
    StreamProvider.autoDispose.family<List<dynamic>, String>((ref, auctionId) {
  return ref.watch(auctionRepositoryProvider).getAuctionBids(auctionId);
});

final auctionCommentsProvider = StreamProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, auctionId) {
  return ref.watch(auctionRepositoryProvider).getAuctionComments(auctionId);
});

final auctionOffersProvider = StreamProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, auctionId) {
  return ref.watch(auctionRepositoryProvider).getAuctionOffers(auctionId);
});

final userByIdProvider =
    FutureProvider.autoDispose.family<UserEntity?, String>((ref, uid) async {
  final res = await ref.watch(userRepositoryProvider).getUserById(uid);
  return res.fold((_) => null, (u) => u);
});

final homeSortProvider = StateProvider<String>((ref) => 'ending_soon');

final savedSearchesProvider =
    StateNotifierProvider<SavedSearchesNotifier, List<String>>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  final demo = ref.watch(localMarketProvider) != null;
  return SavedSearchesNotifier(
      prefs, demo ? 'demo_saved_searches' : 'saved_searches');
});

class SavedSearchesNotifier extends StateNotifier<List<String>> {
  final SharedPreferences _prefs;
  final String _key;

  SavedSearchesNotifier(this._prefs, this._key)
      : super(_prefs.getStringList(_key) ?? []);

  void save(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    final next =
        [trimmed, ...state.where((q) => q != trimmed)].take(8).toList();
    state = next;
    _prefs.setStringList(_key, next);
  }

  void remove(String query) {
    final next = state.where((q) => q != query).toList();
    state = next;
    _prefs.setStringList(_key, next);
  }
}

final recentlyViewedIdsProvider =
    StateNotifierProvider<RecentlyViewedNotifier, List<String>>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  final demo = ref.watch(localMarketProvider) != null;
  return RecentlyViewedNotifier(
      prefs, demo ? 'demo_recently_viewed_ids' : 'recently_viewed_ids');
});

class RecentlyViewedNotifier extends StateNotifier<List<String>> {
  final SharedPreferences _prefs;
  final String _key;

  RecentlyViewedNotifier(this._prefs, this._key)
      : super(_prefs.getStringList(_key) ?? []);

  void record(String auctionId) {
    final next =
        [auctionId, ...state.where((id) => id != auctionId)].take(10).toList();
    state = next;
    _prefs.setStringList(_key, next);
  }
}

final sellerAuctionsProvider = StreamProvider.autoDispose
    .family<List<AuctionEntity>, String>((ref, sellerId) {
  return ref.watch(auctionRepositoryProvider).getSellerAuctions(sellerId);
});

final userBidAuctionsProvider = StreamProvider.autoDispose
    .family<List<AuctionEntity>, String>((ref, userId) {
  return ref.watch(auctionRepositoryProvider).getUserBidAuctions(userId);
});

// Admin Providers
final allAuctionsProvider = StreamProvider<List<AuctionEntity>>((ref) {
  return ref.watch(auctionRepositoryProvider).getAllAuctions();
});

final allUsersProvider = StreamProvider<List<UserEntity>>((ref) {
  return ref.watch(userRepositoryProvider).getAllUsers();
});

// Search
final searchQueryProvider = StateProvider<String>((ref) => '');
final searchResultsProvider = FutureProvider.autoDispose
    .family<List<AuctionEntity>, Map<String, dynamic>>((ref, params) async {
  final result = await ref.watch(auctionRepositoryProvider).searchAuctions(
        query: params['query'],
        category: params['category'],
        minPrice: params['minPrice'],
        maxPrice: params['maxPrice'],
        sortBy: params['sortBy'],
      );
  return result.fold((_) => [], (auctions) => auctions);
});

// Bid placing state
final placeBidLoadingProvider = StateProvider<bool>((ref) => false);
