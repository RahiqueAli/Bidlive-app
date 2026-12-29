import '../../domain/entities/auction_entity.dart';
import '../../domain/entities/bid_entity.dart';
import '../../domain/entities/transaction_entity.dart';
import '../../domain/entities/user_entity.dart';

double _toDouble(dynamic value, [double fallback = 0.0]) {
  if (value == null) return fallback;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString()) ?? fallback;
}

int _toInt(dynamic value, [int fallback = 0]) {
  if (value == null) return fallback;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString()) ?? fallback;
}

DateTime _toDate(dynamic value) {
  if (value == null) return DateTime.now();
  if (value is DateTime) return value;
  return DateTime.tryParse(value.toString()) ?? DateTime.now();
}

UserRole _parseRole(dynamic value) {
  switch (value?.toString()) {
    case 'admin':
      return UserRole.admin;
    case 'seller':
      return UserRole.seller;
    default:
      return UserRole.bidder;
  }
}

AuctionStatus _parseStatus(dynamic value) {
  switch (value?.toString()) {
    case 'scheduled':
    case 'upcoming':
      return AuctionStatus.scheduled;
    case 'ended':
      return AuctionStatus.ended;
    case 'cancelled':
      return AuctionStatus.cancelled;
    case 'live':
    default:
      return AuctionStatus.live;
  }
}

AuctionCondition _parseCondition(dynamic value) {
  switch (value?.toString()) {
    case 'likeNew':
      return AuctionCondition.likeNew;
    case 'used':
      return AuctionCondition.used;
    case 'forParts':
      return AuctionCondition.forParts;
    case 'newItem':
    default:
      return AuctionCondition.newItem;
  }
}

NotificationType _parseNotificationType(dynamic value) {
  switch (value?.toString()) {
    case 'outbid':
      return NotificationType.outbid;
    case 'auctionWon':
      return NotificationType.auctionWon;
    case 'endingSoon':
      return NotificationType.endingSoon;
    case 'shipped':
      return NotificationType.shipped;
    case 'newAuction':
    default:
      return NotificationType.newAuction;
  }
}

UserEntity userFromApi(Map<String, dynamic> j) {
  return UserEntity(
    uid: (j['id'] ?? '').toString(),
    name: (j['name'] ?? '').toString(),
    email: (j['email'] ?? '').toString(),
    avatarUrl: j['avatar_url']?.toString(),
    phone: j['phone']?.toString(),
    role: _parseRole(j['role']),
    walletBalance: _toDouble(j['verified_balance']),
    rating: _toDouble(j['rating'], 5.0),
    reviewCount: _toInt(j['review_count']),
    fcmToken: j['fcm_token']?.toString(),
    createdAt: _toDate(j['created_at']),
  );
}

AuctionEntity auctionFromApi(Map<String, dynamic> j) {
  final rawImages = j['image_urls'];
  final images = rawImages is List
      ? rawImages.map((e) => e.toString()).toList()
      : <String>[];
  final rawSpecs = j['specifications'];
  final specs = rawSpecs is Map
      ? rawSpecs.map((k, v) => MapEntry(k.toString(), v.toString()))
      : <String, String>{};

  return AuctionEntity(
    auctionId: (j['id'] ?? '').toString(),
    sellerId: (j['seller_id'] ?? '').toString(),
    sellerName: (j['seller_name'] ?? 'Seller').toString(),
    sellerAvatarUrl: j['seller_avatar_url']?.toString(),
    title: (j['title'] ?? '').toString(),
    description: (j['description'] ?? '').toString(),
    category: (j['category'] ?? 'General').toString(),
    condition: _parseCondition(j['condition']),
    images: images,
    startingBid: _toDouble(j['starting_price']),
    reservePrice:
        j['reserve_price'] != null ? _toDouble(j['reserve_price']) : null,
    buyItNowPrice:
        j['buy_it_now_price'] != null ? _toDouble(j['buy_it_now_price']) : null,
    currentBid: _toDouble(j['current_bid'], _toDouble(j['starting_price'])),
    publicBid: j['public_bid'] == null ? null : _toDouble(j['public_bid']),
    currentBidderId: j['current_bidder_id']?.toString(),
    currentBidderName: j['current_bidder_name']?.toString(),
    bidCount: _toInt(j['bid_count']),
    startTime: _toDate(j['start_time']),
    endTime: _toDate(j['end_time']),
    status: _parseStatus(j['status']),
    location: j['location']?.toString(),
    specifications: specs,
    createdAt: _toDate(j['created_at']),
  );
}

BidEntity bidFromApi(Map<String, dynamic> j) {
  return BidEntity(
    bidId: (j['id'] ?? '').toString(),
    auctionId: (j['auction_id'] ?? '').toString(),
    bidderId: (j['bidder_id'] ?? '').toString(),
    bidderName: (j['bidder_name'] ?? 'Bidder').toString(),
    amount: _toDouble(j['amount']),
    timestamp: _toDate(j['created_at']),
    isAutoBid: j['is_auto_bid'] == true,
  );
}

NotificationEntity notificationFromApi(Map<String, dynamic> j) {
  return NotificationEntity(
    notificationId: (j['id'] ?? '').toString(),
    userId: (j['user_id'] ?? '').toString(),
    type: _parseNotificationType(j['type']),
    title: (j['title'] ?? '').toString(),
    subtitle: (j['message'] ?? '').toString(),
    isRead: j['is_read'] == true,
    timestamp: _toDate(j['created_at']),
    relatedAuctionId: j['auction_id']?.toString(),
  );
}

TransactionEntity transactionFromApi(Map<String, dynamic> j) {
  return TransactionEntity(
    transactionId: (j['id'] ?? '').toString(),
    userId: (j['user_id'] ?? '').toString(),
    type: (j['type'] ?? '').toString(),
    amount: _toDouble(j['amount']),
    date: _toDate(j['created_at']),
    status: 'Completed',
  );
}

String extractApiError(Object err, [String fallback = 'Request failed']) {
  return fallback;
}
