import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/repositories/public_bids.dart';
import '../../providers/app_providers.dart';

// Use the anonymous client for both real accounts and demo sessions.
// Events are invalidations only. No account data from the socket enters the UI.
final bidActivityProvider = FutureProvider.autoDispose<List<PublicBid>>((ref) {
  final cancel = CancelToken();
  final subscription = ref.watch(publicEventsProvider).listen((event) {
    if (const {'connected', 'bid_placed', 'auction_deleted', 'auction_updated'}
        .contains(event.event)) {
      ref.invalidateSelf();
    }
  });
  ref.onDispose(() {
    subscription.cancel();
    cancel.cancel();
  });
  return loadPublicBids(ref.watch(publicFeedProvider), cancel);
});

class BidActivity extends ConsumerWidget {
  const BidActivity({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feed = ref.watch(bidActivityProvider);
    final colors = context.palette;
    final currency = ref.watch(currencyProvider);
    final date = DateFormat('MMM d · h:mm a');
    return feed.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, __) => Center(
          child: TextButton.icon(
        icon: const Icon(Icons.refresh),
        label: const Text('Couldn’t load bids. Retry'),
        onPressed: () => ref.invalidate(bidActivityProvider),
      )),
      data: (bids) => Center(
          child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780),
        child: ListView.separated(
          padding: EdgeInsets.fromLTRB(
              16, 20, 16, MediaQuery.paddingOf(context).bottom + 24),
          itemCount: bids.isEmpty ? 2 : bids.length + 1,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, i) {
            if (i == 0) {
              return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Recent public bids',
                        style: Theme.of(context).textTheme.headlineMedium),
                    const SizedBox(height: 4),
                    const Text(
                        'The latest 50 bids from registered bidders. Demo bids stay private.'),
                  ]);
            }
            if (bids.isEmpty) {
              return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 64),
                  child: Column(children: [
                    CircleAvatar(
                        radius: 30,
                        backgroundColor: colors.primaryContainer,
                        child: Icon(Icons.gavel_rounded,
                            size: 28, color: colors.onPrimaryContainer)),
                    const SizedBox(height: 16),
                    Text('No public bids yet',
                        style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 6),
                    const Text('New bids will appear here automatically.',
                        textAlign: TextAlign.center),
                  ]));
            }
            final bid = bids[i - 1];
            return Card(
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => context
                    .push('/auction/${Uri.encodeComponent(bid.auctionId)}'),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Expanded(
                              child: Text(bid.title,
                                  style:
                                      Theme.of(context).textTheme.titleLarge)),
                          Icon(Icons.chevron_right,
                              color: colors.onSurfaceVariant),
                        ]),
                        const SizedBox(height: 10),
                        Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              Icon(Icons.gavel_rounded,
                                  color: colors.primary, size: 18),
                              Text(
                                  formatBidPrice(bid.amount, currency,
                                      decimalDigits:
                                          bid.amount % 1 == 0 ? 0 : 2),
                                  style: TextStyle(
                                      color: colors.primary,
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold)),
                              Text('by ${bid.name}',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: colors.onSurface,
                                      fontWeight: FontWeight.w600)),
                            ]),
                        const SizedBox(height: 6),
                        Text(date.format(bid.time),
                            style: Theme.of(context).textTheme.bodySmall),
                      ]),
                ),
              ),
            );
          },
        ),
      )),
    );
  }
}
