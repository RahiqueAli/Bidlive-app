import 'package:bidlive/core/services/local_market.dart';
import 'package:bidlive/core/utils/bid_rules.dart';
import 'package:bidlive/data/repositories/auction_repository_impl.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Optional integration test. The only permitted network request is a public GET.
void main() {
  const url = String.fromEnvironment('BIDLIVE_READONLY_URL');
  test('a practice bid leaves public price and count untouched', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final public = Dio(BaseOptions(baseUrl: url));
    public.interceptors.add(InterceptorsWrapper(onRequest: (request, handler) {
      if (request.method != 'GET' ||
          request.path != '/auctions' ||
          request.data != null ||
          request.headers.containsKey('Authorization')) {
        fail('Only anonymous catalog reads are permitted');
      }
      handler.next(request);
    }));
    final demo = LocalMarket(prefs, public, const Stream.empty());
    addTearDown(demo.dispose);
    addTearDown(() => public.close(force: true));
    final repo = AuctionRepositoryImpl(dio: demo.dio, events: demo.events);
    final lots = await repo.getLiveAuctions().first;
    final lot = lots.firstWhere((a) =>
        a.currentBid < 9000 &&
        a.bidCount == 0 &&
        a.timeRemaining.inMinutes > 10 &&
        a.sellerId != 'demo-user-bidlive');
    final next = BidRules.minimumNextBid(lot.currentBid);
    expect((await repo.placeBid(lot.auctionId, next)).isRight(), isTrue);
    final local = await repo.getAuctionById(lot.auctionId).first;
    expect(local.currentBid, next);
    expect(local.publicBid, lot.currentBid);
    final records = (await public.get<List>('/auctions')).data!;
    final fresh = records.singleWhere((a) => a['id'] == lot.auctionId);
    expect(double.parse(fresh['current_bid'].toString()), lot.currentBid);
    expect(fresh['bid_count'], lot.bidCount);
    // ignore: avoid_print
    print(
        '${lot.title}: practice $next, public ${fresh["current_bid"]}, public bids ${fresh["bid_count"]}');
  }, skip: url.isEmpty);
}
