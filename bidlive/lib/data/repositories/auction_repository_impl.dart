import 'dart:async';
import 'package:dartz/dartz.dart';
import 'package:dio/dio.dart';
import '../../core/errors/failures.dart';
import '../../core/services/ws_service.dart';
import '../../domain/entities/auction_entity.dart';
import '../../domain/entities/bid_entity.dart';
import '../../domain/repositories/auction_repository.dart';
import 'api_mappers.dart';

class AuctionRepositoryImpl implements AuctionRepository {
  AuctionRepositoryImpl({required Dio dio, required Stream<WsEvent> events})
      : _dio = dio,
        _events = events;

  final Dio _dio;
  final Stream<WsEvent> _events;

  String _dioError(DioException e, String fallback) {
    final data = e.response?.data;
    if (data is Map && data['error'] != null) {
      return data['error'].toString();
    }
    return fallback;
  }

  Future<List<AuctionEntity>> _fetchAuctions({
    String? status,
    String? category,
    String? query,
    String? sellerId,
  }) async {
    final res = await _dio.get(
      '/auctions',
      queryParameters: {
        if (status != null) 'status': status,
        if (category != null && category != 'All') 'category': category,
        if (query != null && query.isNotEmpty) 'q': query,
        if (sellerId != null) 'seller_id': sellerId,
      },
    );
    return (res.data as List)
        .map((e) => auctionFromApi(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Stream<List<AuctionEntity>> getLiveAuctions({String? category}) async* {
    yield await _fetchAuctions(status: 'live', category: category);
    await for (final ev in _events) {
      if (const {
        'auction_created',
        'auction_updated',
        'auction_deleted',
        'auction_ended',
        'bid_placed',
      }.contains(ev.event)) {
        yield await _fetchAuctions(status: 'live', category: category);
      }
    }
  }

  @override
  Stream<List<AuctionEntity>> getAuctionsByStatus(AuctionStatus status) async* {
    final statusName = status.name;
    yield await _fetchAuctions(status: statusName);
    await for (final ev in _events) {
      if (const {
        'auction_created',
        'auction_updated',
        'auction_deleted',
        'auction_ended',
        'bid_placed',
      }.contains(ev.event)) {
        yield await _fetchAuctions(status: statusName);
      }
    }
  }

  @override
  Stream<AuctionEntity> getAuctionById(String auctionId) async* {
    final res = await _dio.get('/auctions/$auctionId');
    yield auctionFromApi(res.data as Map<String, dynamic>);
    await for (final ev in _events) {
      if (const {
        'auction_updated',
        'auction_ended',
        'bid_placed',
      }.contains(ev.event)) {
        final updated = await _dio.get('/auctions/$auctionId');
        yield auctionFromApi(updated.data as Map<String, dynamic>);
      }
    }
  }

  @override
  Stream<List<BidEntity>> getAuctionBids(String auctionId) async* {
    Future<List<BidEntity>> fetch() async {
      final res = await _dio.get('/auctions/$auctionId/bids');
      return (res.data as List)
          .map((e) => bidFromApi(e as Map<String, dynamic>))
          .toList();
    }

    yield await fetch();
    await for (final ev in _events) {
      if (ev.event == 'bid_placed') {
        yield await fetch();
      }
    }
  }

  @override
  Stream<List<Map<String, dynamic>>> getAuctionComments(
      String auctionId) async* {
    Future<List<Map<String, dynamic>>> fetch() async {
      final res = await _dio.get('/auctions/$auctionId/comments');
      return (res.data as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    }

    yield await fetch();
    await for (final ev in _events) {
      if (ev.event == 'comment_added') {
        yield await fetch();
      }
    }
  }

  @override
  Future<Either<Failure, void>> addAuctionComment(
    String auctionId,
    String text,
  ) async {
    try {
      await _dio.post(
        '/auctions/$auctionId/comments',
        data: {'text': text},
      );
      return const Right(null);
    } on DioException catch (e) {
      return Left(ServerFailure(_dioError(e, 'Failed to post comment')));
    }
  }

  @override
  Stream<List<Map<String, dynamic>>> getAuctionOffers(String auctionId) async* {
    Future<List<Map<String, dynamic>>> fetch() async {
      final res = await _dio.get('/auctions/$auctionId/offers');
      return (res.data as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    }

    yield await fetch();
    await for (final ev in _events) {
      if (ev.event == 'offer_created' || ev.event == 'offer_updated') {
        yield await fetch();
      }
    }
  }

  @override
  Future<Either<Failure, void>> makeOffer(
    String auctionId,
    double amount, {
    String? note,
  }) async {
    try {
      await _dio.post(
        '/auctions/$auctionId/offers',
        data: {'amount': amount, if (note != null) 'note': note},
      );
      return const Right(null);
    } on DioException catch (e) {
      return Left(ServerFailure(_dioError(e, 'Failed to submit offer')));
    }
  }

  @override
  Future<Either<Failure, void>> respondToOffer(
    String auctionId,
    String offerId,
    bool accept,
  ) async {
    try {
      await _dio.patch(
        '/auctions/$auctionId/offers/$offerId',
        data: {'status': accept ? 'accepted' : 'rejected'},
      );
      return const Right(null);
    } on DioException catch (e) {
      return Left(ServerFailure(_dioError(e, 'Failed to respond to offer')));
    }
  }

  @override
  Future<Either<Failure, List<AuctionEntity>>> searchAuctions({
    String? query,
    String? category,
    double? minPrice,
    double? maxPrice,
    String? sortBy,
  }) async {
    try {
      var list = await _fetchAuctions(category: category, query: query);
      list.removeWhere((auction) => auction.status == AuctionStatus.cancelled);
      if (minPrice != null) {
        list = list.where((a) => a.currentBid >= minPrice).toList();
      }
      if (maxPrice != null) {
        list = list.where((a) => a.currentBid <= maxPrice).toList();
      }
      if (sortBy == 'price_asc') {
        list.sort((a, b) => a.currentBid.compareTo(b.currentBid));
      } else if (sortBy == 'price_desc') {
        list.sort((a, b) => b.currentBid.compareTo(a.currentBid));
      } else if (sortBy == 'ending_soon') {
        list.sort((a, b) => a.endTime.compareTo(b.endTime));
      }
      return Right(list);
    } on DioException catch (e) {
      return Left(ServerFailure(_dioError(e, 'Search failed')));
    }
  }

  @override
  Future<Either<Failure, String>> createAuction(
    AuctionEntity auction,
  ) async {
    try {
      final res = await _dio.post(
        '/auctions',
        data: {
          'title': auction.title,
          'description': auction.description,
          'category': auction.category,
          'condition': auction.condition.name,
          'image_urls': auction.images,
          'starting_price': auction.startingBid,
          'reserve_price': auction.reservePrice,
          'buy_it_now_price': auction.buyItNowPrice,
          'location': auction.location,
          'specifications': auction.specifications,
          'start_time': auction.startTime.toUtc().toIso8601String(),
          'end_time': auction.endTime.toUtc().toIso8601String(),
        },
      );
      return Right((res.data['id'] ?? '').toString());
    } on DioException catch (e) {
      return Left(ServerFailure(_dioError(e, 'Failed to create auction')));
    }
  }

  @override
  Future<Either<Failure, void>> updateAuction(AuctionEntity auction) async {
    try {
      await _dio.patch(
        '/auctions/${auction.auctionId}',
        data: {
          'title': auction.title,
          'description': auction.description,
          'category': auction.category,
          'condition': auction.condition.name,
          'image_urls': auction.images,
          'reserve_price': auction.reservePrice,
          'buy_it_now_price': auction.buyItNowPrice,
          'location': auction.location,
          'specifications': auction.specifications,
          'status': auction.status.name,
        },
      );
      return const Right(null);
    } on DioException catch (e) {
      return Left(ServerFailure(_dioError(e, 'Failed to update auction')));
    }
  }

  @override
  Future<Either<Failure, void>> cancelAuction(String auctionId) async {
    try {
      await _dio.post('/auctions/$auctionId/cancel');
      return const Right(null);
    } on DioException catch (e) {
      return Left(ServerFailure(_dioError(e, 'Failed to cancel auction')));
    }
  }

  @override
  Future<Either<Failure, void>> restartAuction(
    String auctionId,
    Duration newDuration,
  ) async {
    try {
      final hours = newDuration.inHours < 1 ? 1 : newDuration.inHours;
      await _dio.post(
        '/auctions/$auctionId/restart',
        data: {'duration_hours': hours},
      );
      return const Right(null);
    } on DioException catch (e) {
      return Left(ServerFailure(_dioError(e, 'Failed to restart auction')));
    }
  }

  @override
  Future<Either<Failure, void>> placeBid(
      String auctionId, double amount) async {
    try {
      await _dio.post(
        '/auctions/$auctionId/bids',
        data: {'amount': amount},
      );
      return const Right(null);
    } on DioException catch (e) {
      return Left(BidFailure(_dioError(e, 'Failed to place bid')));
    }
  }

  @override
  Future<void> syncExpiredAuctions() async {
    // Handled automatically by Render backend cron job every 30s
  }

  @override
  Future<Either<Failure, void>> buyNow(String auctionId) async {
    try {
      await _dio.post('/auctions/$auctionId/buy-now');
      return const Right(null);
    } on DioException catch (e) {
      return Left(ServerFailure(_dioError(e, 'Buy It Now failed')));
    }
  }

  @override
  Future<Either<Failure, void>> setAutoBid(
    String auctionId,
    double maxAmount,
  ) async {
    try {
      await _dio.post(
        '/auctions/$auctionId/auto-bid',
        data: {'max_amount': maxAmount},
      );
      return const Right(null);
    } on DioException catch (e) {
      return Left(ServerFailure(_dioError(e, 'Failed to set auto-bid')));
    }
  }

  @override
  Future<Either<Failure, void>> addToWatchlist(String auctionId) async {
    try {
      await _dio.post('/watchlist/$auctionId');
      return const Right(null);
    } on DioException catch (e) {
      return Left(ServerFailure(_dioError(e, 'Failed to add to watchlist')));
    }
  }

  @override
  Future<Either<Failure, void>> removeFromWatchlist(String auctionId) async {
    try {
      await _dio.delete('/watchlist/$auctionId');
      return const Right(null);
    } on DioException catch (e) {
      return Left(
          ServerFailure(_dioError(e, 'Failed to remove from watchlist')));
    }
  }

  @override
  Future<bool> isInWatchlist(String auctionId) async {
    final result = await getWatchlist();
    return result.fold(
      (_) => false,
      (list) => list.any((a) => a.auctionId == auctionId),
    );
  }

  @override
  Future<Either<Failure, List<AuctionEntity>>> getWatchlist() async {
    try {
      final res = await _dio.get('/watchlist');
      final list = (res.data as List)
          .map((e) => auctionFromApi(e as Map<String, dynamic>))
          .toList();
      return Right(list);
    } on DioException catch (e) {
      return Left(ServerFailure(_dioError(e, 'Failed to fetch watchlist')));
    }
  }

  @override
  Stream<List<AuctionEntity>> getUserBidAuctions(String userId) async* {
    yield await _myBids(userId);
    await for (final event in _events) {
      if (const {
        'bid_placed',
        'auction_ended',
        'auction_updated',
        'auction_deleted'
      }.contains(event.event)) {
        yield await _myBids(userId);
      }
    }
  }

  Future<List<AuctionEntity>> _myBids(String userId) async {
    try {
      final res = await _dio.get('/users/me/bid-auctions');
      final list = (res.data as List)
          .map((e) => auctionFromApi(e as Map<String, dynamic>))
          .toList();
      return list;
    } catch (_) {
      final all = await _fetchAuctions();
      return all.where((a) => a.currentBidderId == userId).toList();
    }
  }

  @override
  Stream<List<AuctionEntity>> getSellerAuctions(String sellerId) async* {
    yield await _fetchAuctions(sellerId: sellerId);
    await for (final event in _events) {
      if (const {
        'auction_created',
        'bid_placed',
        'auction_ended',
        'auction_updated',
        'auction_deleted'
      }.contains(event.event)) {
        yield await _fetchAuctions(sellerId: sellerId);
      }
    }
  }

  @override
  Stream<List<AuctionEntity>> getAllAuctions() async* {
    yield await _fetchAuctions();
    await for (final ev in _events) {
      if (const {
        'auction_created',
        'auction_updated',
        'auction_deleted',
        'auction_ended',
        'bid_placed',
      }.contains(ev.event)) {
        yield await _fetchAuctions();
      }
    }
  }

  @override
  Future<Either<Failure, void>> deleteAuction(String auctionId) async {
    try {
      await _dio.delete('/auctions/$auctionId');
      return const Right(null);
    } on DioException catch (e) {
      return Left(ServerFailure(_dioError(e, 'Failed to delete auction')));
    }
  }
}
