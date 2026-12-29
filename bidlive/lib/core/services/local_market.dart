import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/bid_rules.dart';
import 'ws_service.dart';

typedef _Row = Map<String, dynamic>;

/// Only fixed, anonymous reads can reach the public marketplace. The local
/// adapter has no way to forward a request, upload a draft, or send a bid.
/// Reuse the repository response formats so screens use the same domain models.
class LocalMarket implements HttpClientAdapter {
  static const uid = 'local-demo';
  static const _key = 'bidlive.practice.v1';
  final SharedPreferences prefs;
  final dio = Dio(BaseOptions(baseUrl: 'https://local.invalid'));
  final _changes = StreamController<WsEvent>.broadcast();
  Stream<WsEvent> get events => _changes.stream;
  late _Row _state;
  Timer? _clock;
  bool _closed = false;
  Future<void> _tail = Future.value();

  final Dio _public;
  List<_Row>? _catalog;
  late final StreamSubscription<WsEvent> _subscription;
  int _ticks = 0;

  LocalMarket(this.prefs, this._public, Stream<WsEvent> updates) {
    _subscription = updates.listen((event) {
      if (_closed) return;
      _catalog = null;
      _emit(event.event);
    });
    dio.httpClientAdapter = this;
    _state = _read(prefs);
    _clock = Timer.periodic(const Duration(seconds: 10), (_) {
      if (_closed) return;
      _advance();
      if (++_ticks % 6 == 0) {
        _catalog = null;
        _emit('auction_updated');
      }
    });
  }

  static _Row profile(SharedPreferences prefs) => _read(prefs)['user'];

  static _Row _read(SharedPreferences prefs) {
    final raw = prefs.getString(_key);
    if (raw != null) return jsonDecode(raw) as _Row;
    return {
      'user': <String, dynamic>{
        'id': uid,
        'name': 'Demo Bidder',
        'email': 'demo@local.invalid',
        'verified_balance': 0
      },
      'lots': <dynamic>[],
      'practice': <String, dynamic>{},
      'bids': <dynamic>[],
      'watchlist': <dynamic>[],
      'transactions': <dynamic>[],
    };
  }

  List get _privateLots => _state['lots'];
  Map get _practice => _state['practice'];

  // Public prices and status stay authoritative. Project a higher practice
  // bid only in this view, never into the public response or a sync queue.
  _Row _project(_Row source) {
    final id = source['id'];
    final _Row lot = {...source, ...?_practice[id] as _Row?};
    final mine = _bids.where((b) => b['auction_id'] == id);
    final price = num.parse(source['current_bid'].toString());
    if (mine.isNotEmpty) {
      lot['public_bid'] = price;
      lot['bid_count'] = (source['bid_count'] ?? 0) + mine.length;
      if (mine.first['amount'] > price && source['status'] == 'live') {
        lot.addAll({
          'current_bid': mine.first['amount'],
          'current_bidder_id': uid,
          'current_bidder_name': _user['name']
        });
      }
    }
    if (lot['status'] == 'live' &&
        !DateTime.parse(lot['end_time']).isAfter(DateTime.now())) {
      lot['status'] = 'ended';
    }
    return lot;
  }

  List get _lots => [..._privateLots, ...?_catalog?.map(_project)];

  Future<void> _readPublic(RequestOptions request) async {
    final path = request.path;
    if (!(path.startsWith('/auctions') ||
        path.startsWith('/watchlist') ||
        path == '/users/me/bid-auctions')) return;
    if (path.startsWith('/auctions/local-') ||
        path.startsWith('/watchlist/local-') ||
        (path == '/auctions' &&
            (request.method == 'POST' ||
                request.queryParameters['seller_id'] == uid))) return;
    if (_catalog == null) {
      final response = await _public.get<List>('/auctions');
      _catalog = response.data!.cast<_Row>();
    }
    final parts = request.uri.pathSegments;
    if (request.method == 'GET' &&
        parts.length == 3 &&
        parts.first == 'auctions' &&
        ['bids', 'comments'].contains(parts.last) &&
        _catalog!.any((lot) => lot['id'] == parts[1])) {
      final history = await _public.get<List>(
          '/auctions/${Uri.encodeComponent(parts[1])}/${parts.last}');
      request.extra['publicHistory'] = history.data!;
    }
  }

  List get _bids => _state['bids'];
  _Row get _user => _state['user'];
  String get _now => DateTime.now().toUtc().toIso8601String();

  void _emit(String event) {
    if (!_closed) _changes.add(WsEvent(event: event));
  }

  void _advance() {
    final now = DateTime.now();
    for (final lot in _privateLots) {
      if (lot['status'] == 'scheduled' &&
          !DateTime.parse(lot['start_time']).isAfter(now)) {
        lot['status'] = 'live';
        _emit('auction_updated');
      }
      if (lot['status'] == 'live' &&
          !DateTime.parse(lot['end_time']).isAfter(now)) {
        lot['status'] = 'ended';
        _emit('auction_ended');
      }
    }
  }

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) {
    final result = _tail.then((_) async {
      if (_closed) throw StateError('Demo session ended');
      _advance();
      final writing = options.method != 'GET';
      final previous = writing ? jsonEncode(_state) : null;
      try {
        await _readPublic(options);
        if (_closed) throw StateError('Demo session ended');
        final (data, event) = _route(options);
        if (writing && !await prefs.setString(_key, jsonEncode(_state))) {
          throw StateError('Local storage is full');
        }
        if (event != null) _emit(event);
        return _response(data, 200);
      } on DioException {
        return _response(
            {'error': 'Could not load live auctions. Please refresh.'}, 503);
      } catch (e) {
        if (previous != null) _state = jsonDecode(previous);
        return _response({
          'error': e is StateError
              ? e.message
              : 'Unable to save demo data on this device.'
        }, 400);
      }
    });
    _tail = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  ResponseBody _response(dynamic data, int status) =>
      ResponseBody.fromString(jsonEncode(data), status, headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      });

  (dynamic, String?) _route(RequestOptions request) {
    final method = request.method;
    final path = request.path;
    final q = request.queryParameters;
    final body = Map<String, dynamic>.from(request.data ?? {});
    final List saved = _state['watchlist'];
    final id = 'local-${DateTime.now().microsecondsSinceEpoch}';
    if (method == 'GET') {
      switch (path) {
        case '/auth/me':
          return (_user, null);
        case '/notifications':
          return ([], null);
        case '/transactions':
          return ([], null);
        case '/users/me/bid-auctions':
          return (
            _lots
                .where((a) => _bids.any((b) => b['auction_id'] == a['id']))
                .toList(),
            null
          );
        case '/watchlist':
          return (_lots.where((a) => saved.contains(a['id'])).toList(), null);
        case '/auctions':
          final search = (q['q'] ?? '').toString().toLowerCase();
          return (
            _lots
                .where((a) =>
                    ['status', 'category', 'seller_id']
                        .every((key) => q[key] == null || q[key] == a[key]) &&
                    ['title', 'category', 'description'].any((key) =>
                        a[key].toString().toLowerCase().contains(search)))
                .toList(),
            null
          );
      }
    }
    if (method == 'POST' && path == '/auctions') {
      final price = body['starting_price'] as num;
      if (price <= 0 ||
          !DateTime.parse(body['end_time'])
              .isAfter(DateTime.parse(body['start_time']))) {
        throw StateError('Check the starting price and auction dates.');
      }
      final lot = {
        ...body,
        'id': id,
        'seller_id': uid,
        'seller_name': _user['name'],
        'created_at': _now,
        'current_bid': price,
        'bid_count': 0,
        'status': DateTime.parse(body['start_time']).isAfter(DateTime.now())
            ? 'scheduled'
            : 'live'
      };
      _privateLots.insert(0, lot);
      return (lot, 'auction_created');
    }
    final parts = request.uri.pathSegments;
    if (parts.length < 2 || !['auctions', 'watchlist'].contains(parts.first)) {
      throw StateError('Unavailable in local demo.');
    }
    final _Row lot = _lots.firstWhere((a) => a['id'] == parts[1],
        orElse: () => throw StateError('Demo lot not found.'));
    if (parts.first == 'watchlist') {
      saved.remove(parts[1]);
      if (method == 'POST') saved.add(parts[1]);
      return ({}, 'watchlist_updated');
    }
    final action = parts.length > 2 ? parts[2] : '';
    if (method == 'GET') {
      if (action.isEmpty) return (lot, null);
      if (action == 'bids') {
        final history = [
          ..._bids.where((b) => b['auction_id'] == parts[1]),
          ...?request.extra['publicHistory'] as List?
        ];
        history.sort((a, b) => num.parse(b['amount'].toString())
            .compareTo(num.parse(a['amount'].toString())));
        return (history, null);
      }
      if (action == 'comments')
        return (
          [
            ...?lot['comments'] as List?,
            ...?request.extra['publicHistory'] as List?
          ],
          null
        );
      if (action == 'offers') return (lot[action] ?? [], null);
    }
    if (lot['seller_id'] == uid) {
      if (method == 'DELETE' && action.isEmpty) {
        _privateLots.remove(lot);
        return ({}, 'auction_deleted');
      }
      if (method == 'PATCH' && action.isEmpty) {
        lot.addAll(body);
        return (lot, 'auction_updated');
      }
      if (method == 'POST' && action == 'cancel') {
        lot['status'] = 'cancelled';
        return (lot, 'auction_updated');
      }
      if (method == 'POST' && action == 'restart') {
        lot['status'] = 'live';
        lot['start_time'] = _now;
        lot['end_time'] = DateTime.now()
            .toUtc()
            .add(Duration(hours: body['duration_hours']))
            .toIso8601String();
        return (lot, 'auction_updated');
      }
      throw StateError('You cannot bid on your own listing.');
    }
    if (method != 'POST' || lot['status'] != 'live')
      throw StateError('Action unavailable.');
    final _Row local = _practice[parts[1]] ??= <String, dynamic>{};
    if (action == 'comments' || action == 'offers') {
      final List entries = local[action] ??= <dynamic>[];
      entries.insert(0, {
        ...body,
        'id': id,
        'user_id': uid,
        'user_name': _user['name'],
        'buyer_id': uid,
        'buyer_name': _user['name'],
        'status': 'pending',
        'created_at': _now
      });
      return ({}, action == 'comments' ? 'comment_added' : 'offer_created');
    }
    final minimum =
        BidRules.minimumNextBid(double.parse(lot['current_bid'].toString()));
    if (action == 'auto-bid') {
      if (body['max_amount'] < minimum)
        throw StateError('Raise the maximum bid.');
      local['max_amount'] = body['max_amount'];
      return ({}, 'auction_updated');
    }
    if (action == 'bids' || action == 'buy-now') {
      final buy = action == 'buy-now';
      final amount = num.tryParse(
          (buy ? lot['buy_it_now_price'] : body['amount']).toString());
      if (amount == null || !amount.isFinite || (!buy && amount < minimum))
        throw StateError('Invalid bid.');
      if (buy) {
        local['status'] = 'ended';
      }
      _bids.insert(0, {
        'id': id,
        'auction_id': parts[1],
        'amount': amount,
        'bidder_id': uid,
        'bidder_name': _user['name'],
        'created_at': _now
      });
      return ({}, 'bid_placed');
    }
    throw StateError('Unavailable in local demo.');
  }

  void dispose() => dio.close(force: true);

  @override
  void close({bool force = false}) {
    _closed = true;
    _subscription.cancel();
    _clock?.cancel();
    _changes.close();
  }
}
