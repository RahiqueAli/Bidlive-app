// lib/presentation/screens/home/home_screen.dart

import 'dart:ui';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/bid_rules.dart';
import '../../../domain/entities/auction_entity.dart';
import '../../../domain/entities/bid_entity.dart';
import '../../providers/app_providers.dart';
import '../../widgets/auction_card.dart';
import '../../widgets/countdown_timer.dart';
import '../../widgets/skeleton_card.dart';

class _Palette {
  static const primary = Color(0xFFB45309);
  static const accent = Color(0xFFF59E0B);
  static const accentText = Color(0xFFFBBF24);
  static const primaryContainer = Color(0xFF78350F);
  static const onPrimaryContainer = Color(0xFFFEF3C7);
  static const secondary = Color(0xFF047857);
  static const secondaryContainer = Color(0xFFD1FAE5);
  static const liveEmerald = Color(0xFF34D399);
  static const surface = Color(0xFF0C0C0E);
  static const surfaceLow = Color(0xFF141418);
  static const surfaceContainer = Color(0xFF1C1C22);
  static const surfaceHigh = Color(0xFF26262F);
  static const onSurface = Color(0xFFF8FAFC);
  static const onSurfaceVariant = Color(0xFFA8A8B3);
  static const outlineVariant = Color(0xFF32323E);
}

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _searchCtrl = TextEditingController();
  String _searchText = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<AuctionEntity> _applyFilterAndSort(
    List<AuctionEntity> auctions,
    String sortBy,
    String? currentUserId,
  ) {
    final q = _searchText.trim().toLowerCase();
    var list = auctions.where((a) {
      // User's own uploaded items live under My Auctions (/my-auctions), not Home
      if (currentUserId != null && a.sellerId == currentUserId) {
        return false;
      }
      if (q.isEmpty) return true;
      return a.title.toLowerCase().contains(q) ||
          a.description.toLowerCase().contains(q) ||
          a.category.toLowerCase().contains(q);
    }).toList();

    switch (sortBy) {
      case 'highest_bid':
        list.sort((a, b) => b.currentBid.compareTo(a.currentBid));
        break;
      case 'most_bids':
        list.sort((a, b) => b.bidCount.compareTo(a.bidCount));
        break;
      case 'ending_soon':
      default:
        list.sort((a, b) => a.endTime.compareTo(b.endTime));
        break;
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider).value;
    final selectedCategory = ref.watch(selectedCategoryProvider);
    final selectedSort = ref.watch(homeSortProvider);
    final currency = ref.watch(currencyProvider);
    final auctionsAsync = ref.watch(liveAuctionsProvider(selectedCategory));
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isDesktop = screenWidth >= 900;

    final gridCols = screenWidth >= 1150
        ? 4
        : screenWidth >= 820
            ? 3
            : screenWidth >= 540
                ? 2
                : 1;

    return Scaffold(
      backgroundColor: _Palette.surface,
      body: Stack(
        children: [
          // Ambient background glow orbs
          const Positioned.fill(child: _AmbientBackdrop()),

          Column(
            children: [
              // Sticky Frosted Top Navigation Shell
              _TopNavBar(
                searchController: _searchCtrl,
                onSearchChanged: (v) => setState(() => _searchText = v),
                onSearchSubmitted: () {
                  final q = _searchCtrl.text.trim();
                  if (q.isNotEmpty) {
                    ref.read(searchQueryProvider.notifier).state = q;
                    context.push('/explore');
                  }
                },
                walletBalance: user?.walletBalance ?? 0.0,
                currency: currency,
                onToggleCurrency: () =>
                    ref.read(currencyProvider.notifier).toggle(),
                userName: user?.name ?? 'Bidder',
                avatarUrl: user?.avatarUrl,
                showInlineSearch: isDesktop,
              ),

              // Scrollable Main Feed
              Expanded(
                child: RefreshIndicator(
                  color: _Palette.accent,
                  backgroundColor: _Palette.surfaceContainer,
                  onRefresh: () async {
                    await ref
                        .read(auctionRepositoryProvider)
                        .syncExpiredAuctions();
                    ref.invalidate(liveAuctionsProvider(selectedCategory));
                  },
                  child: CustomScrollView(
                    slivers: [
                      // Featured Hero Strip
                      SliverToBoxAdapter(
                        child: auctionsAsync.when(
                          loading: () => const SizedBox(height: 16),
                          error: (_, __) => const SizedBox(height: 16),
                          data: (auctions) {
                            if (auctions.isEmpty) {
                              return const SizedBox(height: 16);
                            }
                            final featured = auctions.reduce(
                              (a, b) => a.currentBid >= b.currentBid ? a : b,
                            );
                            return _PageContainer(
                              padding:
                                  const EdgeInsets.fromLTRB(20, 20, 20, 12),
                              child: _FeaturedHeroStrip(
                                auction: featured,
                                isWide: isDesktop,
                              ),
                            );
                          },
                        ),
                      ),

                      // Marketplace Pulse Strip (4 KPI tiles)
                      SliverToBoxAdapter(
                        child: auctionsAsync.when(
                          loading: () => const SizedBox.shrink(),
                          error: (_, __) => const SizedBox.shrink(),
                          data: (auctions) => _PageContainer(
                            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                            child: _MarketplacePulseStrip(
                              auctions: auctions,
                              isWide: screenWidth >= 760,
                            ),
                          ),
                        ),
                      ),

                      // Category Filter Header + Chips
                      SliverToBoxAdapter(
                        child: _PageContainer(
                          padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      const Text(
                                        'Live Auctions',
                                        style: TextStyle(
                                          color: _Palette.onSurface,
                                          fontSize: 22,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: -0.3,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      auctionsAsync.maybeWhen(
                                        data: (list) {
                                          final count = _applyFilterAndSort(
                                            list,
                                            selectedSort,
                                            user?.uid,
                                          ).length;
                                          return Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 10, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: _Palette.surfaceHigh,
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                            child: Text(
                                              '$count ${count == 1 ? 'lot' : 'lots'}',
                                              style: const TextStyle(
                                                color:
                                                    _Palette.onSurfaceVariant,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                fontFeatures: [
                                                  FontFeature.tabularFigures(),
                                                ],
                                              ),
                                            ),
                                          );
                                        },
                                        orElse: () => const SizedBox.shrink(),
                                      ),
                                    ],
                                  ),
                                  Row(
                                    children: [
                                      if (screenWidth >= 560)
                                        _SortDropdown(
                                          value: selectedSort,
                                          onChanged: (v) => ref
                                              .read(homeSortProvider.notifier)
                                              .state = v,
                                        ),
                                      const SizedBox(width: 12),
                                      GestureDetector(
                                        onTap: () => context.push('/explore'),
                                        child: const Row(
                                          children: [
                                            Text(
                                              'Explore All',
                                              style: TextStyle(
                                                color: _Palette.accentText,
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            SizedBox(width: 4),
                                            Icon(
                                              Icons.arrow_forward_rounded,
                                              size: 16,
                                              color: _Palette.accentText,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              SizedBox(
                                height: 38,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: AppConstants.categories.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(width: 8),
                                  itemBuilder: (_, i) {
                                    final cat = AppConstants.categories[i];
                                    final isSelected = cat == selectedCategory;
                                    return GestureDetector(
                                      onTap: () => ref
                                          .read(
                                              selectedCategoryProvider.notifier)
                                          .state = cat,
                                      child: AnimatedContainer(
                                        duration:
                                            const Duration(milliseconds: 140),
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 16),
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? _Palette.primary
                                              : _Palette.surfaceContainer
                                                  .withValues(alpha: 0.78),
                                          borderRadius:
                                              BorderRadius.circular(999),
                                          border: isSelected
                                              ? null
                                              : Border.all(
                                                  color:
                                                      _Palette.outlineVariant,
                                                ),
                                        ),
                                        child: Text(
                                          cat,
                                          style: TextStyle(
                                            color: isSelected
                                                ? Colors.white
                                                : _Palette.onSurfaceVariant,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Auction Card Grid
                      auctionsAsync.when(
                        loading: () => SliverToBoxAdapter(
                          child: _PageContainer(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
                            child: GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: gridCols,
                                crossAxisSpacing: 18,
                                mainAxisSpacing: 18,
                                mainAxisExtent: 340,
                              ),
                              itemCount: 8,
                              itemBuilder: (_, __) => const SkeletonCard(),
                            ),
                          ),
                        ),
                        error: (e, _) => SliverToBoxAdapter(
                          child: _PageContainer(
                            padding: const EdgeInsets.all(40),
                            child: Center(
                              child: Text(
                                'Failed to load auctions: $e',
                                style: const TextStyle(
                                  color: _Palette.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                        ),
                        data: (auctions) {
                          final filtered = _applyFilterAndSort(
                            auctions,
                            selectedSort,
                            user?.uid,
                          );
                          if (filtered.isEmpty) {
                            return SliverToBoxAdapter(
                              child: _PageContainer(
                                padding:
                                    const EdgeInsets.fromLTRB(20, 24, 20, 110),
                                child: Container(
                                  padding: const EdgeInsets.all(40),
                                  decoration: BoxDecoration(
                                    color: _Palette.surfaceContainer
                                        .withValues(alpha: 0.7),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                        color: _Palette.outlineVariant),
                                  ),
                                  child: const Column(
                                    children: [
                                      Icon(Icons.gavel_rounded,
                                          size: 40,
                                          color: _Palette.onSurfaceVariant),
                                      SizedBox(height: 12),
                                      Text(
                                        'No live auctions match this filter.',
                                        style: TextStyle(
                                          color: _Palette.onSurface,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }

                          return SliverToBoxAdapter(
                            child: _PageContainer(
                              padding:
                                  const EdgeInsets.fromLTRB(20, 0, 20, 108),
                              child: GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: gridCols,
                                  crossAxisSpacing: 18,
                                  mainAxisSpacing: 18,
                                  mainAxisExtent: gridCols == 1 ? 375 : 338,
                                ),
                                itemCount: filtered.length,
                                itemBuilder: (_, i) => AuctionCard(
                                  auction: filtered[i],
                                  index: i,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PageContainer extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const _PageContainer({
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 20),
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1280),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class _AmbientBackdrop extends StatelessWidget {
  const _AmbientBackdrop();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        children: [
          Container(color: _Palette.surface),
          Positioned(
            top: -180,
            left: -140,
            child: Container(
              width: 560,
              height: 560,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    _Palette.primary.withValues(alpha: 0.22),
                    _Palette.accent.withValues(alpha: 0.06),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -180,
            right: -140,
            child: Container(
              width: 580,
              height: 580,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    _Palette.secondary.withValues(alpha: 0.28),
                    _Palette.liveEmerald.withValues(alpha: 0.08),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TopNavBar extends StatelessWidget {
  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onSearchSubmitted;
  final double walletBalance;
  final AppCurrency currency;
  final VoidCallback onToggleCurrency;
  final String userName;
  final String? avatarUrl;
  final bool showInlineSearch;

  const _TopNavBar({
    required this.searchController,
    required this.onSearchChanged,
    required this.onSearchSubmitted,
    required this.walletBalance,
    required this.currency,
    required this.onToggleCurrency,
    required this.userName,
    this.avatarUrl,
    required this.showInlineSearch,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          decoration: BoxDecoration(
            color: _Palette.surfaceLow.withValues(alpha: 0.84),
            border: const Border(
              bottom: BorderSide(color: _Palette.outlineVariant, width: 1),
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1280),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  child: Row(
                    children: [
                      // Brand logo (original app_logo.png preserved)
                      GestureDetector(
                        onTap: () => context.go('/'),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: _Palette.surfaceContainer,
                                borderRadius: BorderRadius.circular(8),
                                border:
                                    Border.all(color: _Palette.outlineVariant),
                              ),
                              child: Image.asset(
                                'assets/images/app_logo.png',
                                fit: BoxFit.contain,
                              ),
                            ),
                            const SizedBox(width: 10),
                            const Text(
                              'BidLive',
                              style: TextStyle(
                                color: _Palette.onSurface,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ],
                        ),
                      ),

                      if (showInlineSearch) ...[
                        const SizedBox(width: 24),
                        Expanded(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 560),
                            child: TextField(
                              controller: searchController,
                              onChanged: onSearchChanged,
                              onSubmitted: (_) => onSearchSubmitted(),
                              style: const TextStyle(
                                color: _Palette.onSurface,
                                fontSize: 14,
                              ),
                              decoration: InputDecoration(
                                hintText:
                                    'Search watches, cameras, fine art, vehicles...',
                                hintStyle: const TextStyle(
                                  color: _Palette.onSurfaceVariant,
                                  fontSize: 14,
                                ),
                                prefixIcon: const Icon(
                                  Icons.search_rounded,
                                  color: _Palette.onSurfaceVariant,
                                  size: 20,
                                ),
                                filled: true,
                                fillColor: _Palette.surfaceContainer
                                    .withValues(alpha: 0.78),
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 12),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(
                                      color: _Palette.outlineVariant),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(
                                      color: _Palette.outlineVariant),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(
                                      color: _Palette.accent, width: 1.2),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ] else
                        const Spacer(),

                      const SizedBox(width: 12),

                      if (!showInlineSearch)
                        IconButton(
                          icon: const Icon(Icons.search_rounded,
                              color: _Palette.onSurface),
                          onPressed: () => context.push('/explore'),
                        ),

                      if (MediaQuery.sizeOf(context).width >= 600) ...[
                        ElevatedButton.icon(
                          onPressed: () => context.push('/create-auction'),
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('Sell'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _Palette.primary,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            textStyle: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],

                      // Currency toggle pill (USD / INR)
                      GestureDetector(
                        onTap: onToggleCurrency,
                        child: Container(
                          height: 38,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: _Palette.surfaceContainer
                                .withValues(alpha: 0.78),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: _Palette.outlineVariant),
                          ),
                          child: Row(
                            children: [
                              Text(
                                currency == AppCurrency.inr ? '₹ INR' : '\$ USD',
                                style: const TextStyle(
                                  color: _Palette.accentText,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(width: 8),

                      // Wallet pill
                      GestureDetector(
                        onTap: () => context.push('/wallet'),
                        child: Container(
                          height: 38,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: _Palette.surfaceContainer
                                .withValues(alpha: 0.78),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: _Palette.outlineVariant),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.account_balance_wallet_outlined,
                                color: _Palette.liveEmerald,
                                size: 16,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                formatBidPrice(
                                  walletBalance,
                                  currency,
                                  decimalDigits: 0,
                                ),
                                style: const TextStyle(
                                  color: _Palette.onSurface,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(width: 8),

                      // Notification bell
                      GestureDetector(
                        onTap: () => context.go('/notifications'),
                        child: Stack(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: _Palette.surfaceContainer
                                    .withValues(alpha: 0.78),
                                shape: BoxShape.circle,
                                border:
                                    Border.all(color: _Palette.outlineVariant),
                              ),
                              child: const Icon(
                                Icons.notifications_outlined,
                                color: _Palette.onSurface,
                                size: 19,
                              ),
                            ),
                            Positioned(
                              top: 7,
                              right: 8,
                              child: Container(
                                width: 7,
                                height: 7,
                                decoration: const BoxDecoration(
                                  color: _Palette.accent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(width: 8),

                      // Avatar
                      GestureDetector(
                        onTap: () => context.go('/profile'),
                        child: CircleAvatar(
                          radius: 18,
                          backgroundColor: _Palette.primaryContainer,
                          backgroundImage:
                              (avatarUrl != null && avatarUrl!.isNotEmpty)
                                  ? NetworkImage(avatarUrl!)
                                  : null,
                          child: (avatarUrl == null || avatarUrl!.isEmpty)
                              ? Text(
                                  userName.isNotEmpty
                                      ? userName[0].toUpperCase()
                                      : 'B',
                                  style: const TextStyle(
                                    color: _Palette.onPrimaryContainer,
                                    fontWeight: FontWeight.w700,
                                  ),
                                )
                              : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FeaturedHeroStrip extends ConsumerWidget {
  final AuctionEntity auction;
  final bool isWide;

  const _FeaturedHeroStrip({
    required this.auction,
    required this.isWide,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currency = ref.watch(currencyProvider);
    final bidsAsync = ref.watch(auctionBidsProvider(auction.auctionId));
    final nextMin = auction.currentBid + BidRules.nextIncrement(auction.currentBid);

    final leftContent = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: _Palette.secondary,
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 3.5,
                    backgroundColor: _Palette.secondaryContainer,
                  ),
                  SizedBox(width: 6),
                  Text(
                    'LIVE FEATURED LOT',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: _Palette.surfaceContainer.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: _Palette.outlineVariant),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.schedule_rounded,
                      size: 14, color: _Palette.liveEmerald),
                  const SizedBox(width: 5),
                  CountdownTimer(
                    endTime: auction.endTime,
                    compact: true,
                    style: const TextStyle(
                      color: _Palette.liveEmerald,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: _Palette.surfaceContainer.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: _Palette.outlineVariant),
              ),
              child: Text(
                auction.reserveMet ? 'Reserve Met' : 'No Reserve',
                style: const TextStyle(
                  color: _Palette.onSurface,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          auction.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: _Palette.onSurface,
            fontSize: isWide ? 36 : 26,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.7,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          auction.description,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: _Palette.onSurfaceVariant,
            fontSize: 14,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 20,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Current Bid (${auction.bidCount} bids)',
                  style: const TextStyle(
                    color: _Palette.onSurfaceVariant,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  formatBidPrice(auction.currentBid, currency),
                  style: const TextStyle(
                    color: _Palette.accentText,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ElevatedButton.icon(
                  onPressed: () =>
                      context.push('/auction/${auction.auctionId}'),
                  icon: const Text('Bid Now'),
                  label: const Icon(Icons.arrow_forward_rounded, size: 18),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _Palette.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  onPressed: () =>
                      context.push('/auction/${auction.auctionId}'),
                  icon: const Icon(Icons.visibility_outlined, size: 18),
                  label: const Text('Inspect Lot'),
                  style: OutlinedButton.styleFrom(
                    backgroundColor:
                        _Palette.surfaceContainer.withValues(alpha: 0.78),
                    foregroundColor: _Palette.onSurface,
                    side: const BorderSide(color: _Palette.outlineVariant),
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );

    final rightPanel = ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _Palette.surfaceLow.withValues(alpha: 0.82),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _Palette.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: _Palette.outlineVariant.withValues(alpha: 0.6),
                    ),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Live Bid Activity',
                      style: TextStyle(
                        color: _Palette.onSurface,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'Next min: ${formatBidPrice(nextMin, currency)}',
                      style: const TextStyle(
                        color: _Palette.liveEmerald,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              bidsAsync.when(
                loading: () => const Text(
                  'Loading live bids...',
                  style: TextStyle(
                    color: _Palette.onSurfaceVariant,
                    fontSize: 13,
                  ),
                ),
                error: (_, __) => const Text(
                  'Unable to load bid history',
                  style: TextStyle(
                    color: _Palette.onSurfaceVariant,
                    fontSize: 13,
                  ),
                ),
                data: (rawBids) {
                  final bids = rawBids.whereType<BidEntity>().take(3).toList();
                  if (bids.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        'No bids yet — be the first to open this lot!',
                        style: TextStyle(
                          color: _Palette.onSurfaceVariant,
                          fontSize: 13,
                        ),
                      ),
                    );
                  }
                  return Column(
                    children: bids.asMap().entries.map((entry) {
                      final i = entry.key;
                      final b = entry.value;
                      final initials = b.bidderName.trim().isNotEmpty
                          ? b.bidderName
                              .trim()
                              .split(' ')
                              .take(2)
                              .map((w) => w[0].toUpperCase())
                              .join()
                          : 'B';
                      return Padding(
                        padding: EdgeInsets.only(bottom: i < 2 ? 10 : 0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 13,
                                  backgroundColor: i == 0
                                      ? _Palette.primaryContainer
                                      : _Palette.surfaceHigh,
                                  child: Text(
                                    initials,
                                    style: TextStyle(
                                      color: i == 0
                                          ? _Palette.onPrimaryContainer
                                          : _Palette.onSurface,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  b.bidderName,
                                  style: TextStyle(
                                    color: i == 0
                                        ? _Palette.onSurface
                                        : _Palette.onSurfaceVariant,
                                    fontSize: 13,
                                    fontWeight: i == 0
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              formatBidPrice(b.amount, currency),
                              style: TextStyle(
                                color: i == 0
                                    ? _Palette.accentText
                                    : _Palette.onSurface,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          color: _Palette.surfaceContainer,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _Palette.outlineVariant),
        ),
        child: Stack(
          children: [
            // Background photo
            Positioned.fill(
              child: CachedNetworkImage(
                imageUrl: auction.thumbnailUrl,
                fit: BoxFit.cover,
                errorWidget: (_, __, ___) =>
                    Container(color: _Palette.surfaceContainer),
              ),
            ),
            // Dark gradient scrim
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      _Palette.surface.withValues(alpha: 0.96),
                      _Palette.surface.withValues(alpha: 0.88),
                      _Palette.surface.withValues(alpha: 0.62),
                    ],
                  ),
                ),
              ),
            ),
            // Content
            Padding(
              padding: EdgeInsets.all(isWide ? 32 : 20),
              child: isWide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(flex: 7, child: leftContent),
                        const SizedBox(width: 28),
                        Expanded(flex: 5, child: rightPanel),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        leftContent,
                        const SizedBox(height: 18),
                        rightPanel,
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MarketplacePulseStrip extends ConsumerWidget {
  final List<AuctionEntity> auctions;
  final bool isWide;

  const _MarketplacePulseStrip({
    required this.auctions,
    required this.isWide,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currency = ref.watch(currencyProvider);
    final totalBids = auctions.fold<int>(0, (s, a) => s + a.bidCount);
    final endingUnderHour = auctions
        .where((a) =>
            a.isLive &&
            a.timeRemaining.inSeconds > 0 &&
            a.timeRemaining.inMinutes <= 60)
        .length;
    final topLot = auctions.isEmpty
        ? 0.0
        : auctions.map((a) => a.currentBid).reduce((a, b) => a > b ? a : b);

    final tiles = [
      _PulseTile(
        icon: Icons.bolt_rounded,
        iconColor: _Palette.accentText,
        value: '${auctions.length}',
        label: 'Live Auctions',
      ),
      _PulseTile(
        icon: Icons.trending_up_rounded,
        iconColor: _Palette.liveEmerald,
        value: '$totalBids',
        label: 'Total Bids',
      ),
      _PulseTile(
        icon: Icons.timer_outlined,
        iconColor: _Palette.accentText,
        value: '$endingUnderHour',
        label: 'Ending Under 1h',
      ),
      _PulseTile(
        icon: Icons.verified_outlined,
        iconColor: _Palette.liveEmerald,
        value: formatBidPrice(topLot, currency),
        label: 'Top Lot',
      ),
    ];

    if (isWide) {
      return Row(
        children: [
          for (var i = 0; i < tiles.length; i++) ...[
            Expanded(child: tiles[i]),
            if (i < tiles.length - 1) const SizedBox(width: 14),
          ],
        ],
      );
    }

    return Column(
      children: [
        Row(
          children: [
            Expanded(child: tiles[0]),
            const SizedBox(width: 12),
            Expanded(child: tiles[1]),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: tiles[2]),
            const SizedBox(width: 12),
            Expanded(child: tiles[3]),
          ],
        ),
      ],
    );
  }
}

class _PulseTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;

  const _PulseTile({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: _Palette.surfaceContainer.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _Palette.outlineVariant),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: _Palette.surfaceHigh,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _Palette.onSurface,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _Palette.onSurfaceVariant,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SortDropdown extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;

  const _SortDropdown({
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: _Palette.surfaceContainer.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _Palette.outlineVariant),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: ['ending_soon', 'highest_bid', 'most_bids'].contains(value)
              ? value
              : 'ending_soon',
          dropdownColor: _Palette.surfaceContainer,
          icon: const Icon(Icons.keyboard_arrow_down_rounded,
              size: 16, color: _Palette.onSurfaceVariant),
          style: const TextStyle(
            color: _Palette.onSurfaceVariant,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
          items: const [
            DropdownMenuItem(value: 'ending_soon', child: Text('Ending Soon')),
            DropdownMenuItem(value: 'highest_bid', child: Text('Highest Bid')),
            DropdownMenuItem(value: 'most_bids', child: Text('Most Bids')),
          ],
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      ),
    );
  }
}
