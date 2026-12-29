import 'dart:async';
import 'package:bidlive/domain/entities/user_entity.dart';
import 'package:bidlive/core/services/local_market.dart';
import 'package:bidlive/data/repositories/api_mappers.dart';
import 'package:bidlive/data/repositories/auction_repository_impl.dart';
import 'package:bidlive/presentation/providers/app_providers.dart';
import 'package:bidlive/core/services/api_client.dart';
import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Dio publicFeed({num price = 80}) {
  final feed = Dio(BaseOptions(baseUrl: 'https://public.invalid'));
  feed.interceptors.add(InterceptorsWrapper(onRequest: (req, handler) {
    expect(req.method, 'GET');
    expect(req.headers.containsKey('Authorization'), false);
    expect(req.data, isNull);
    expect(req.queryParameters, isEmpty);
    expect(req.path, anyOf('/auctions', '/auctions/sample-audio/bids'));
    handler.resolve(Response(
        requestOptions: req,
        data: req.path.endsWith('/bids')
            ? [
                {
                  'id': 'real-bid',
                  'amount': '80.00',
                  'bidder_name': 'Online bidder',
                  'auction_id': 'sample-audio'
                }
              ]
            : [
                for (final id in ['sample-audio', 'sample-watch'])
                  {
                    'id': id,
                    'seller_id': 'seller',
                    'title': 'Live auction',
                    'current_bid':
                        id == 'sample-audio' ? price.toString() : '320.00',
                    'bid_count': 1,
                    'status': 'live',
                    'end_time': DateTime.now()
                        .add(const Duration(days: 1))
                        .toIso8601String()
                  }
              ]));
  }));
  return feed;
}

void main() {
  test('Switching from demo to an online account never uploads local activity',
      () async {
    final prefs = await SharedPreferences.getInstance();
    final users = StreamController<UserEntity?>();
    final scope = ProviderContainer(overrides: [
      publicFeedProvider.overrideWithValue(publicFeed()),
      publicEventsProvider.overrideWithValue(const Stream.empty()),
      sharedPreferencesProvider.overrideWithValue(prefs),
      authStateProvider.overrideWith((ref) => users.stream),
    ]);
    addTearDown(users.close);
    addTearDown(scope.dispose);
    final calls = <String>[];
    final spy = InterceptorsWrapper(onRequest: (options, handler) {
      calls.add('${options.method} ${options.path}');
      handler.resolve(Response(
          requestOptions: options,
          data: options.method == 'GET'
              ? [
                  {
                    'id': 'online-lot',
                    'title': 'Online only',
                    'current_bid': 10
                  }
                ]
              : {'id': 'online-created'}));
    });
    ApiClient.instance.dio.interceptors.insert(0, spy);
    addTearDown(() => ApiClient.instance.dio.interceptors.remove(spy));
    users.add(userFromApi(LocalMarket.profile(prefs)));
    await scope.read(authStateProvider.future);
    final local = scope.read(auctionRepositoryProvider);
    expect((await local.placeBid('sample-audio', 85)).isRight(), true);
    users.add(null);
    await Future<void>.delayed(Duration.zero);
    users.add(userFromApi({'id': 'real-user'}));
    await Future<void>.delayed(Duration.zero);
    final online = scope.read(auctionRepositoryProvider);
    expect(calls, isEmpty);
    final lot = (await online.getLiveAuctions().first).single;
    expect(lot.title, 'Online only');
    await online.placeBid(lot.auctionId, 15);
    await online.createAuction(lot);
    expect(calls,
        ['GET /auctions', 'POST /auctions/online-lot/bids', 'POST /auctions']);
    users.add(userFromApi(LocalMarket.profile(prefs)));
    await Future<void>.delayed(Duration.zero);
    final restored = scope.read(auctionRepositoryProvider);
    expect(
        (await restored.getAuctionById('sample-audio').first).currentBid, 85);
    expect(calls.length, 3);
  });
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    dotenv.testLoad(fileInput: 'API_BASE_URL=https://online.invalid');
  });

  test(
      'Local bids and listings survive reopening but never reach another installation',
      () async {
    final prefs = await SharedPreferences.getInstance();
    final market = LocalMarket(prefs, publicFeed(), const Stream.empty());
    final repo = AuctionRepositoryImpl(dio: market.dio, events: market.events);
    final event = market.events.first;
    expect((await repo.placeBid('sample-audio', 85)).isRight(), true);
    expect((await event).event, 'bid_placed');
    final view = await repo.getAuctionById('sample-audio').first;
    expect(view.publicBid, 80);
    expect(view.currentBid, 85);
    final history = await repo.getAuctionBids('sample-audio').first;
    expect(history.map((b) => b.amount), [85, 80]);
    final higher =
        LocalMarket(prefs, publicFeed(price: 110), const Stream.empty());
    expect((await higher.dio.get('/auctions/sample-audio')).data['current_bid'],
        '110');
    higher.dispose();
    expect(
        (await repo.getUserBidAuctions(LocalMarket.uid).first)
            .single
            .currentBid,
        85);
    final item = auctionFromApi({
      'title': 'Device only',
      'starting_price': 100,
      'image_urls': ['data:image/png;base64,YWJj'],
      'start_time': DateTime.now().subtract(const Duration(minutes: 1)),
      'end_time': DateTime.now().add(const Duration(days: 2)),
    });
    final created = await repo.createAuction(item);
    final id = created.getOrElse(() => '');
    expect(id, startsWith('local-'));
    expect((await repo.placeBid(id, 150)).isLeft(), true);
    expect((await repo.getSellerAuctions(LocalMarket.uid).first).single.images,
        item.images);
    await expectLater(
        market.dio.post('/unknown'), throwsA(isA<DioException>()));
    market.dispose();
    final reopened = LocalMarket(prefs, publicFeed(), const Stream.empty());
    addTearDown(reopened.dispose);
    expect(
        (await reopened.dio.get('/auctions/sample-audio')).data['current_bid'],
        85);
    expect(
        (await reopened.dio.get('/auctions/$id')).data['title'], 'Device only');
    SharedPreferences.setMockInitialValues({});
    final other = LocalMarket(await SharedPreferences.getInstance(),
        publicFeed(), const Stream.empty());
    addTearDown(other.dispose);
    expect((await other.dio.get('/auctions/sample-audio')).data['current_bid'],
        '80');
    await expectLater(
        other.dio.get('/auctions/$id'), throwsA(isA<DioException>()));
  });

  test('Demo sign-in, activity and sign-out never touch online Dio', () async {
    final prefs = await SharedPreferences.getInstance();
    final scope = ProviderContainer(overrides: [
      publicFeedProvider.overrideWithValue(publicFeed()),
      publicEventsProvider.overrideWithValue(const Stream.empty()),
      sharedPreferencesProvider.overrideWithValue(prefs)
    ]);
    addTearDown(scope.dispose);
    final calls = <String>[];
    final spy = InterceptorsWrapper(onRequest: (options, handler) {
      calls.add(options.path);
      handler.reject(DioException(requestOptions: options));
    });
    ApiClient.instance.dio.interceptors.insert(0, spy);
    addTearDown(() => ApiClient.instance.dio.interceptors.remove(spy));
    final auth = scope.read(authRepositoryProvider);
    await scope.read(authStateProvider.future);
    final signedIn = auth.authStateChanges.firstWhere((user) => user != null);
    expect((await auth.signInAsDemo()).isRight(), true);
    await signedIn;
    await Future<void>.delayed(Duration.zero);
    expect(scope.read(localMarketProvider), isNotNull);
    final repo = scope.read(auctionRepositoryProvider);
    expect((await repo.placeBid('sample-watch', 345)).isRight(), true);
    expect((await auth.getCurrentUser())?.uid, LocalMarket.uid);
    expect(await ApiClient.instance.getToken(), isNull);
    await auth.signOut();
    await Future<void>.delayed(Duration.zero);
    expect(scope.read(localMarketProvider), isNull);
    expect(await auth.getCurrentUser(), isNull);
    expect(calls, isEmpty);
  });
}
