// lib/presentation/widgets/auction_card.dart

import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:bidlive/core/theme/app_theme.dart';
import 'lot_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../domain/entities/auction_entity.dart';
import '../providers/app_providers.dart';
import 'countdown_timer.dart';

class AuctionCard extends ConsumerStatefulWidget {
  final AuctionEntity auction;
  final int index;

  const AuctionCard({super.key, required this.auction, this.index = 0});

  static SliverGridDelegate grid(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final columns = width < 360
        ? 1
        : width < 720
            ? 2
            : width < 1060
                ? 3
                : 4;
    final extra =
        (MediaQuery.textScalerOf(context).scale(15) - 15).clamp(0, 30);
    return SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        crossAxisSpacing: 12,
        mainAxisSpacing: 14,
        mainAxisExtent:
            (width < 530 && columns == 2 ? 308 : 352) + extra * 7.0);
  }

  @override
  ConsumerState<AuctionCard> createState() => _AuctionCardState();
}

class _AuctionCardState extends ConsumerState<AuctionCard> {
  bool _hovered = false;
  bool? _localWatched;

  @override
  Widget build(BuildContext context) {
    final auction = widget.auction;
    final currency = ref.watch(currencyProvider);
    final watchlist = ref.watch(watchlistProvider).value ?? const [];
    final isWatched =
        _localWatched ?? watchlist.any((a) => a.auctionId == auction.auctionId);

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: () => context.push('/auction/${auction.auctionId}'),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          decoration: BoxDecoration(
            color: context.palette.surfaceContainer.withValues(alpha: 0.78),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: _hovered
                  ? context.palette.primary.withValues(alpha: 0.65)
                  : context.palette.outlineVariant,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // The photo uses only the space left after the title and bid footer.
              Expanded(
                  child: Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    color: context.palette.surfaceContainerLow,
                    child: LotImage(
                      imageUrl: auction.thumbnailUrl,
                      fit: BoxFit.cover,
                      placeholder: (_, __) => Container(
                        color: context.palette.surfaceContainerLow,
                        child: Center(
                          child: Icon(Icons.image_outlined,
                              color: context.palette.onSurfaceVariant),
                        ),
                      ),
                      errorWidget: (_, __, ___) => Container(
                        color: context.palette.surfaceContainerLow,
                        child: Center(
                          child: Icon(Icons.gavel_rounded,
                              color: context.palette.onSurfaceVariant,
                              size: 28),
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
                              color: context.palette.surface
                                  .withValues(alpha: 0.78),
                              shape: BoxShape.circle,
                              border: Border.all(
                                  color: context.palette.outlineVariant),
                            ),
                            child: Icon(
                              isWatched
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              size: 18,
                              color: isWatched
                                  ? context.palette.primary
                                  : context.palette.onSurface,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              )),

              // Card body
              Padding(
                padding: const EdgeInsets.all(12),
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
                            color: context.palette.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            auction.category,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: context.palette.onSurfaceVariant,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                            height:
                                (MediaQuery.textScalerOf(context).scale(15) *
                                        2.6)
                                    .ceilToDouble(),
                            child: Text(
                              auction.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.palette.onSurface,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                height: 1.3,
                              ),
                            )),
                      ],
                    ),

                    const SizedBox(height: 10),
                    // Price & Countdown row
                    Container(
                      padding: const EdgeInsets.only(top: 10),
                      decoration: BoxDecoration(
                        border: Border(
                          top: BorderSide(
                            color: context.palette.outlineVariant
                                .withValues(alpha: 0.65),
                          ),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                              child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Current Bid',
                                        style: TextStyle(
                                          color:
                                              context.palette.onSurfaceVariant,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        formatBidPrice(
                                            auction.currentBid, currency),
                                        style: TextStyle(
                                          color: context.palette.primary,
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
                                          fontFeatures: [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ))),
                          const SizedBox(width: 6),
                          Flexible(
                              child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerRight,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        '${auction.bidCount} ${auction.bidCount == 1 ? 'bid' : 'bids'}',
                                        style: TextStyle(
                                          color:
                                              context.palette.onSurfaceVariant,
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
                                          style: TextStyle(
                                            color: context.palette.secondary,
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
                                          style: TextStyle(
                                            color: context
                                                .palette.onSurfaceVariant,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                    ],
                                  ))),
                        ],
                      ),
                    ),
                  ],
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
            ? const Color(0xFF9333EA).withValues(alpha: 0.94)
            : const Color(0xFF38304A).withValues(alpha: 0.92);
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
