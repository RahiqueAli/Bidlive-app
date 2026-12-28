// lib/presentation/widgets/auction_card.dart

import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import '../../domain/entities/auction_entity.dart';
import '../providers/app_providers.dart';
import 'countdown_timer.dart';

class AuctionCard extends ConsumerStatefulWidget {
  final AuctionEntity auction;
  final int index;

  const AuctionCard({super.key, required this.auction, this.index = 0});

  @override
  ConsumerState<AuctionCard> createState() => _AuctionCardState();
}

class _AuctionCardState extends ConsumerState<AuctionCard> {
  static const _surface = Color(0xFF0C0C0E);
  static const _surfaceLow = Color(0xFF141418);
  static const _surfaceContainer = Color(0xFF1C1C22);
  static const _surfaceHigh = Color(0xFF26262F);
  static const _onSurface = Color(0xFFF8FAFC);
  static const _onSurfaceVariant = Color(0xFFA8A8B3);
  static const _outlineVariant = Color(0xFF32323E);
  static const _accent = Color(0xFFF59E0B);
  static const _accentText = Color(0xFFFBBF24);
  static const _liveEmerald = Color(0xFF34D399);

  bool _hovered = false;
  bool? _localWatched;

  @override
  Widget build(BuildContext context) {
    final auction = widget.auction;
    final currency = NumberFormat.currency(symbol: '\$', decimalDigits: 0);
    final watchlist = ref.watch(watchlistProvider).value ?? const [];
    final isWatched = _localWatched ??
        watchlist.any((a) => a.auctionId == auction.auctionId);

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: () => context.push('/auction/${auction.auctionId}'),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          decoration: BoxDecoration(
            color: _surfaceContainer.withValues(alpha: 0.78),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: _hovered
                  ? _accent.withValues(alpha: 0.65)
                  : _outlineVariant,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 4:3 Image Header
              Stack(
                children: [
                  AspectRatio(
                    aspectRatio: 4 / 3,
                    child: Container(
                      color: _surfaceLow,
                      child: CachedNetworkImage(
                        imageUrl: auction.thumbnailUrl,
                        fit: BoxFit.cover,
                        placeholder: (_, __) => Container(
                          color: _surfaceLow,
                          child: const Center(
                            child: Icon(Icons.image_outlined,
                                color: _onSurfaceVariant),
                          ),
                        ),
                        errorWidget: (_, __, ___) => Container(
                          color: _surfaceLow,
                          child: const Center(
                            child: Icon(Icons.gavel_rounded,
                                color: _onSurfaceVariant, size: 28),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Top-left LIVE pill
                  Positioned(
                    top: 10,
                    left: 10,
                    child: _StatusBadge(status: auction.status),
                  ),
                  // Top-right Watchlist heart button
                  Positioned(
                    top: 10,
                    right: 10,
                    child: GestureDetector(
                      onTap: () async {
                        final next = !isWatched;
                        setState(() => _localWatched = next);
                        final repo = ref.read(auctionRepositoryProvider);
                        if (next) {
                          await repo.addToWatchlist(auction.auctionId);
                        } else {
                          await repo.removeFromWatchlist(auction.auctionId);
                        }
                        ref.invalidate(watchlistProvider);
                      },
                      child: ClipOval(
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: _surface.withValues(alpha: 0.78),
                              shape: BoxShape.circle,
                              border: Border.all(color: _outlineVariant),
                            ),
                            child: Icon(
                              isWatched
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              size: 18,
                              color: isWatched ? _accent : _onSurface,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              // Card body
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: _surfaceHigh,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              auction.category,
                              style: const TextStyle(
                                color: _onSurfaceVariant,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            auction.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _onSurface,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),

                      // Price & Countdown row
                      Container(
                        padding: const EdgeInsets.only(top: 10),
                        decoration: BoxDecoration(
                          border: Border(
                            top: BorderSide(
                              color: _outlineVariant.withValues(alpha: 0.65),
                            ),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Current Bid',
                                  style: TextStyle(
                                    color: _onSurfaceVariant,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  currency.format(auction.currentBid),
                                  style: const TextStyle(
                                    color: _accentText,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '${auction.bidCount} ${auction.bidCount == 1 ? 'bid' : 'bids'}',
                                  style: const TextStyle(
                                    color: _onSurfaceVariant,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 2),
                                if (auction.isLive)
                                  CountdownTimer(
                                    endTime: auction.endTime,
                                    compact: true,
                                    style: const TextStyle(
                                      color: _liveEmerald,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  )
                                else
                                  Text(
                                    auction.status.name.toUpperCase(),
                                    style: const TextStyle(
                                      color: _onSurfaceVariant,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    )
        .animate()
        .fadeIn(delay: Duration(milliseconds: (widget.index % 8) * 50))
        .slideY(begin: 0.05);
  }
}

class _StatusBadge extends StatelessWidget {
  final AuctionStatus status;
  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final isLive = status == AuctionStatus.live;
    final bg = isLive
        ? const Color(0xFF047857).withValues(alpha: 0.94)
        : status == AuctionStatus.scheduled
            ? const Color(0xFFB45309).withValues(alpha: 0.94)
            : const Color(0xFF32323E).withValues(alpha: 0.92);
    final label = isLive
        ? 'LIVE'
        : status == AuctionStatus.scheduled
            ? 'UPCOMING'
            : status.name.toUpperCase();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isLive) ...[
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: Color(0xFFD1FAE5),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }
}
