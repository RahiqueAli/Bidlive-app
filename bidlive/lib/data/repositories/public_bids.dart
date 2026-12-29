import 'package:dio/dio.dart';

/// Only public auction data and a display label are retained.
class PublicBid {
  final String auctionId, title, name;
  final double amount;
  final DateTime time;

  PublicBid._(this.auctionId, this.title, this.name, this.amount, this.time);

  static final _contact =
      RegExp(r'@|https?://|www\.|(?:\d[ .()+-]*){7}', caseSensitive: false);

  factory PublicBid.fromJson(Map row) {
    final name = (row['bidder_name'] as String? ?? '').trim();
    return PublicBid._(
      row['auction_id'] as String,
      row['title'] as String,
      name.isEmpty || _contact.hasMatch(name) ? 'Bidder' : name,
      double.parse(row['amount'].toString()),
      DateTime.parse(row['created_at']).toLocal(),
    );
  }
}

Future<List<PublicBid>> loadPublicBids(Dio client, CancelToken cancel,
    {bool allowLegacy = const bool.fromEnvironment('BIDLIVE_PREVIEW')}) async {
  try {
    final response =
        await client.get<List>('/bid-activity', cancelToken: cancel);
    return response.data!.cast<Map>().map(PublicBid.fromJson).toList();
  } on DioException catch (e) {
    if (!allowLegacy || e.response?.statusCode != 404) rethrow;
  }

  // The local preview can run against the previous hosted server until release.
  // Only read its public catalog and histories, never locally projected bids.
  const privateIds = {'demo-user-bidlive', 'local-demo'};
  final catalog = await client.get<List>('/auctions', cancelToken: cancel);
  final result = <PublicBid>[];
  for (final lot in catalog.data!.cast<Map>()) {
    if (!{'live', 'ended'}.contains(lot['status']) ||
        privateIds.contains(lot['seller_id']) ||
        lot['bid_count'] == 0) continue;
    final id = Uri.encodeComponent(lot['id']);
    final history =
        await client.get<List>('/auctions/$id/bids', cancelToken: cancel);
    for (final row in history.data!.cast<Map>()) {
      if (row['bidder_id'] == null || privateIds.contains(row['bidder_id']))
        continue;
      result.add(PublicBid.fromJson({...row, 'title': lot['title']}));
    }
  }
  result.sort((a, b) => b.time.compareTo(a.time));
  return result.take(50).toList();
}
