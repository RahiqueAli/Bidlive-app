// lib/presentation/screens/home/home_screen.dart

import 'dart:async';
import 'dart:ui';
import '../../widgets/lot_image.dart';
import 'package:flutter/material.dart';
import 'package:bidlive/core/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_constants.dart';
import '../../../domain/entities/auction_entity.dart';
import '../../providers/app_providers.dart';
import '../../widgets/auction_card.dart';
import '../../widgets/countdown_timer.dart';
import '../../widgets/skeleton_card.dart';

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
      backgroundColor: context.palette.surface,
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
                  color: context.palette.primary,
                  backgroundColor: context.palette.surfaceContainer,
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
                            final featured = _applyFilterAndSort(
                              auctions,
                              'highest_bid',
                              user?.uid,
                            )..removeWhere((a) =>
                                !a.isLive ||
                                !a.endTime.isAfter(DateTime.now()));
                            if (featured.isEmpty) {
                              return const SizedBox(height: 16);
                            }
                            return _PageContainer(
                              padding:
                                  const EdgeInsets.fromLTRB(20, 20, 20, 12),
                              child: _FeaturedCarousel(
                                auctions: featured,
                                isWide: isDesktop,
                              ),
                            );
                          },
                        ),
                      ),

                      // Marketplace totals
                      SliverToBoxAdapter(
                        child: auctionsAsync.when(
                          loading: () => const SizedBox.shrink(),
                          error: (_, __) => const SizedBox.shrink(),
                          data: (auctions) => _PageContainer(
                            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                            child: _MarketplacePulseStrip(
                              auctions: auctions,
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
                                      Text(
                                        'Live Auctions',
                                        style: TextStyle(
                                          color: context.palette.onSurface,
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
                                              color: context
                                                  .palette.surfaceContainerHigh,
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                            child: Text(
                                              '$count ${count == 1 ? 'lot' : 'lots'}',
                                              style: TextStyle(
                                                color: context
                                                    .palette.onSurfaceVariant,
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
                                        child: Row(
                                          children: [
                                            Text(
                                              'Explore All',
                                              style: TextStyle(
                                                color: context.palette.primary,
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            SizedBox(width: 4),
                                            Icon(
                                              Icons.arrow_forward_rounded,
                                              size: 16,
                                              color: context.palette.primary,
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
                                height: 76,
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
                                      child: _CategoryTile(
                                          label: cat, selected: isSelected),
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
                                style: TextStyle(
                                  color: context.palette.onSurfaceVariant,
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
                                    color: context.palette.surfaceContainer
                                        .withValues(alpha: 0.7),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                        color: context.palette.outlineVariant),
                                  ),
                                  child: Column(
                                    children: [
                                      Icon(Icons.gavel_rounded,
                                          size: 40,
                                          color:
                                              context.palette.onSurfaceVariant),
                                      SizedBox(height: 12),
                                      Text(
                                        'No live auctions match this filter.',
                                        style: TextStyle(
                                          color: context.palette.onSurface,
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
                              padding: EdgeInsets.fromLTRB(20, 0, 20,
                                  MediaQuery.paddingOf(context).bottom + 20),
                              child: GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: gridCols,
                                  crossAxisSpacing: 18,
                                  mainAxisSpacing: 18,
                                  mainAxisExtent:
                                      (gridCols == 1 ? 375.0 : 350.0) +
                                          (MediaQuery.textScalerOf(context)
                                                          .scale(15) -
                                                      15)
                                                  .clamp(0, 30) *
                                              7,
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
          Container(color: context.palette.surface),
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
                    AppTheme.brand.withValues(alpha: 0.22),
                    context.palette.primary.withValues(alpha: 0.06),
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
                    context.palette.secondary.withValues(alpha: 0.28),
                    context.palette.secondary.withValues(alpha: 0.08),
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
    final width = MediaQuery.sizeOf(context).width;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          decoration: BoxDecoration(
            color: context.palette.surfaceContainerLow.withValues(alpha: 0.84),
            border: Border(
              bottom:
                  BorderSide(color: context.palette.outlineVariant, width: 1),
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
                                color: context.palette.surfaceContainer,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                    color: context.palette.outlineVariant),
                              ),
                              child: Image.asset(
                                'assets/images/app_logo.png',
                                fit: BoxFit.contain,
                              ),
                            ),
                            if (width >= 385) const SizedBox(width: 10),
                            if (width >= 385)
                              Text(
                                'BidLive',
                                style: TextStyle(
                                  color: context.palette.onSurface,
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
                              style: TextStyle(
                                color: context.palette.onSurface,
                                fontSize: 14,
                              ),
                              decoration: InputDecoration(
                                hintText:
                                    'Search watches, cameras, fine art, vehicles...',
                                hintStyle: TextStyle(
                                  color: context.palette.onSurfaceVariant,
                                  fontSize: 14,
                                ),
                                prefixIcon: Icon(
                                  Icons.search_rounded,
                                  color: context.palette.onSurfaceVariant,
                                  size: 20,
                                ),
                                filled: true,
                                fillColor: context.palette.surfaceContainer
                                    .withValues(alpha: 0.78),
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 12),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                      color: context.palette.outlineVariant),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                      color: context.palette.outlineVariant),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                      color: context.palette.primary,
                                      width: 1.2),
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
                          icon: Icon(Icons.search_rounded,
                              color: context.palette.onSurface),
                          onPressed: () => context.push('/explore'),
                        ),

                      TextButton.icon(
                        onPressed: () => context.push('/compare'),
                        icon:
                            const Icon(Icons.compare_arrows_rounded, size: 20),
                        label: const Text('Compare'),
                        style: TextButton.styleFrom(
                          foregroundColor: context.palette.primary,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          textStyle: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(width: 6),
                      if (width >= 700) ...[
                        ElevatedButton.icon(
                          onPressed: () => context.push('/create-auction'),
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('Sell'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.brand,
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
                            color: context.palette.surfaceContainer
                                .withValues(alpha: 0.78),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                                color: context.palette.outlineVariant),
                          ),
                          child: Row(
                            children: [
                              Text(
                                currency == AppCurrency.inr
                                    ? '₹ INR'
                                    : '\$ USD',
                                style: TextStyle(
                                  color: context.palette.primary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Wallet pill
                      if (width >= 600) ...[
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () => context.push('/wallet'),
                          child: Container(
                            height: 38,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: context.palette.surfaceContainer
                                  .withValues(alpha: 0.78),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                  color: context.palette.outlineVariant),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.account_balance_wallet_outlined,
                                  color: context.palette.secondary,
                                  size: 16,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  formatBidPrice(
                                    walletBalance,
                                    currency,
                                    decimalDigits: 0,
                                  ),
                                  style: TextStyle(
                                    color: context.palette.onSurface,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: [
                                      FontFeature.tabularFigures()
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      // Notification bell
                      if (width >= 490) ...[
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () => context.go('/notifications'),
                          child: Stack(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: context.palette.surfaceContainer
                                      .withValues(alpha: 0.78),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                      color: context.palette.outlineVariant),
                                ),
                                child: Icon(
                                  Icons.notifications_outlined,
                                  color: context.palette.onSurface,
                                  size: 19,
                                ),
                              ),
                              Positioned(
                                top: 7,
                                right: 8,
                                child: Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: context.palette.primary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Avatar
                      ],
                      if (width >= 350) ...[
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () => context.go('/profile'),
                          child: CircleAvatar(
                            radius: 18,
                            backgroundColor: context.palette.primaryContainer,
                            backgroundImage:
                                (avatarUrl != null && avatarUrl!.isNotEmpty)
                                    ? NetworkImage(avatarUrl!)
                                    : null,
                            child: (avatarUrl == null || avatarUrl!.isEmpty)
                                ? Text(
                                    userName.isNotEmpty
                                        ? userName[0].toUpperCase()
                                        : 'B',
                                    style: TextStyle(
                                      color: context.palette.onPrimaryContainer,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  )
                                : null,
                          ),
                        ),
                      ],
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

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.label, required this.selected});
  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final (icon, tint) = switch (label) {
      'Electronics' => (Icons.devices_rounded, 0xff84c5ff),
      'Art' => (Icons.palette_outlined, 0xffff9dba),
      'Jewellery' => (Icons.diamond_outlined, 0xffffcc74),
      'Vehicles' => (Icons.directions_car_outlined, 0xff62e2c1),
      'Collectibles' => (Icons.style_outlined, 0xffbfacff),
      'Fashion' => (Icons.checkroom_rounded, 0xfffbab74),
      'Furniture' => (Icons.chair_outlined, 0xff92d4ef),
      'Sports' => (Icons.sports_basketball_outlined, 0xfff3ad85),
      'Books' => (Icons.menu_book_rounded, 0xffa6dbc4),
      'All' => (Icons.grid_view_rounded, 0xffdec8ff),
      _ => (Icons.category_outlined, 0xffcec3df),
    };
    return Semantics(
        selected: selected,
        button: true,
        child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            constraints: const BoxConstraints(minWidth: 76),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
                color: selected
                    ? context.palette.primaryContainer
                    : context.palette.surfaceContainer,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                    color: selected
                        ? context.palette.primary
                        : context.palette.outlineVariant)),
            child:
                Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon,
                  color: context.palette.brightness == Brightness.dark
                      ? Color(tint)
                      : Color.lerp(Color(tint), Colors.black, .42),
                  size: 24),
              const SizedBox(height: 7),
              Text(label,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: selected
                          ? context.palette.onPrimaryContainer
                          : context.palette.onSurfaceVariant))
            ])));
  }
}

class _FeaturedCarousel extends StatefulWidget {
  final List<AuctionEntity> auctions;
  final bool isWide;

  const _FeaturedCarousel({required this.auctions, required this.isWide});

  @override
  State<_FeaturedCarousel> createState() => _FeaturedCarouselState();
}

class _FeaturedCarouselState extends State<_FeaturedCarousel> {
  Timer? _timer;
  String? _id;
  bool _paused = false;
  bool _touching = false;
  int _direction = 1;
  // Cycle four indicators even when the catalog has many more lots.
  int _dot = 0;
  int get _dotCount => widget.auctions.length.clamp(1, 4);

  int get _index {
    final i = widget.auctions.indexWhere((a) => a.auctionId == _id);
    return i < 0 ? 0 : i;
  }

  @override
  void initState() {
    super.initState();
    _id = widget.auctions.first.auctionId;
    _schedule();
  }

  @override
  void didUpdateWidget(_FeaturedCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    _id = widget.auctions[_index].auctionId;
    _dot %= _dotCount;
    if ((oldWidget.auctions.length > 1) != (widget.auctions.length > 1)) {
      _schedule();
    }
  }

  void _schedule() {
    _timer?.cancel();
    if (_paused || _touching || widget.auctions.length < 2) return;
    _timer = Timer(const Duration(seconds: 6), () {
      if (TickerMode.valuesOf(context).enabled &&
          ModalRoute.of(context)?.isCurrent != false &&
          !MediaQuery.disableAnimationsOf(context)) {
        _move(1);
      } else {
        _schedule();
      }
    });
  }

  void _move(int step) {
    final lots = widget.auctions;
    final next = (_index + step) % lots.length;
    setState(() {
      _direction = step.sign;
      _dot = (_dot + step) % _dotCount;
      _id = lots[next].auctionId;
    });
    _schedule();
  }

  void _hold(bool value) {
    _touching = value;
    _schedule();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final index = _index;
    final lot = widget.auctions[index];
    final count = widget.auctions.length;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Column(
      children: [
        Listener(
          onPointerDown: (_) => _hold(true),
          onPointerUp: (_) => _hold(false),
          onPointerCancel: (_) => _hold(false),
          child: GestureDetector(
            onHorizontalDragEnd: count == 1
                ? null
                : (details) {
                    final speed = details.primaryVelocity ?? 0;
                    if (speed.abs() > 100) _move(speed < 0 ? 1 : -1);
                  },
            child: AnimatedSize(
              duration:
                  reduced ? Duration.zero : const Duration(milliseconds: 200),
              alignment: Alignment.topCenter,
              child: ClipRect(
                child: AnimatedSwitcher(
                  duration: reduced
                      ? Duration.zero
                      : const Duration(milliseconds: 420),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) {
                    final incoming = child.key == ValueKey(lot.auctionId);
                    final start = _direction * (incoming ? 1.0 : -1.0);
                    return IgnorePointer(
                      ignoring: !incoming,
                      child: SlideTransition(
                        position:
                            Tween(begin: Offset(start, 0), end: Offset.zero)
                                .animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: _FeaturedHeroStrip(
                    key: ValueKey(lot.auctionId),
                    auction: lot,
                    isWide: widget.isWide,
                  ),
                ),
              ),
            ),
          ),
        ),
        if (count > 1)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(_dotCount, (i) {
              final active = i == _dot;
              final step = i - _dot;
              return Semantics(
                button: true,
                selected: active,
                label: active
                    ? (_paused ? 'Resume slideshow' : 'Pause slideshow')
                    : 'Move ${step.abs()} lots ${step > 0 ? "forward" : "back"}',
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () {
                    if (!active) return _move(step);
                    setState(() => _paused = !_paused);
                    _schedule();
                  },
                  child: SizedBox(
                    width: 24,
                    height: 36,
                    child: Center(
                      child: AnimatedContainer(
                        duration: reduced
                            ? Duration.zero
                            : const Duration(milliseconds: 300),
                        curve: Curves.easeOut,
                        width: active ? 9 : 6,
                        height: active ? 9 : 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: active
                              ? context.palette.primary
                              : context.palette.outline,
                          boxShadow: active
                              ? [
                                  BoxShadow(
                                      color: context.palette.primary,
                                      blurRadius: 6,
                                      spreadRadius: 1),
                                  BoxShadow(
                                      color: Color(0x999333EA),
                                      blurRadius: 14,
                                      spreadRadius: 3),
                                ]
                              : const [],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
      ],
    );
  }
}

class _FeaturedHeroStrip extends ConsumerWidget {
  final AuctionEntity auction;
  final bool isWide;

  const _FeaturedHeroStrip({
    super.key,
    required this.auction,
    required this.isWide,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currency = ref.watch(currencyProvider);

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
                color: const Color(0xff047857),
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 3.5,
                    backgroundColor: Color(0xffd1fae5),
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
                color: context.palette.surfaceContainer.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: context.palette.outlineVariant),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.schedule_rounded,
                      size: 14, color: context.palette.secondary),
                  const SizedBox(width: 5),
                  CountdownTimer(
                    endTime: auction.endTime,
                    compact: true,
                    style: TextStyle(
                      color: context.palette.secondary,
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
                color: context.palette.surfaceContainer.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: context.palette.outlineVariant),
              ),
              child: Text(
                auction.reserveMet ? 'Reserve Met' : 'No Reserve',
                style: TextStyle(
                  color: context.palette.onSurface,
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
            color: context.palette.onSurface,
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
          style: TextStyle(
            color: context.palette.onSurfaceVariant,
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
                  style: TextStyle(
                    color: context.palette.onSurfaceVariant,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  formatBidPrice(auction.currentBid, currency),
                  style: TextStyle(
                    color: context.palette.primary,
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
                    backgroundColor: AppTheme.brand,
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
                    backgroundColor: context.palette.surfaceContainer
                        .withValues(alpha: 0.78),
                    foregroundColor: context.palette.onSurface,
                    side: BorderSide(color: context.palette.outlineVariant),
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

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          color: context.palette.surfaceContainer,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.palette.outlineVariant),
        ),
        child: Stack(
          children: [
            // Background photo
            Positioned.fill(
              child: LotImage(
                imageUrl: auction.thumbnailUrl,
                fit: BoxFit.cover,
                errorWidget: (_, __, ___) =>
                    Container(color: context.palette.surfaceContainer),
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
                      context.palette.surface.withValues(alpha: 0.96),
                      context.palette.surface.withValues(alpha: 0.88),
                      context.palette.surface.withValues(alpha: 0.62),
                    ],
                  ),
                ),
              ),
            ),
            // Content
            Padding(
              padding: EdgeInsets.all(isWide ? 32 : 20),
              child: SizedBox(width: double.infinity, child: leftContent),
            ),
          ],
        ),
      ),
    );
  }
}

class _MarketplacePulseStrip extends StatelessWidget {
  final List<AuctionEntity> auctions;

  const _MarketplacePulseStrip({required this.auctions});

  @override
  Widget build(BuildContext context) {
    final totalBids = auctions.fold<int>(0, (s, a) => s + a.bidCount);
    return Row(children: [
      Expanded(
          child: _PulseTile(
        icon: Icons.bolt_rounded,
        iconColor: context.palette.primary,
        value: '${auctions.length}',
        label: 'Live Auctions',
      )),
      const SizedBox(width: 12),
      Expanded(
          child: _PulseTile(
        icon: Icons.trending_up_rounded,
        iconColor: context.palette.secondary,
        value: '$totalBids',
        label: 'Total Bids',
      )),
    ]);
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
      padding: EdgeInsets.symmetric(
          horizontal: MediaQuery.sizeOf(context).width < 400 ? 8 : 14,
          vertical: 12),
      decoration: BoxDecoration(
        color: context.palette.surfaceContainer.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.palette.outlineVariant),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: context.palette.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: context.palette.onSurface,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: context.palette.onSurfaceVariant,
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
        color: context.palette.surfaceContainer.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: context.palette.outlineVariant),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: ['ending_soon', 'highest_bid', 'most_bids'].contains(value)
              ? value
              : 'ending_soon',
          dropdownColor: context.palette.surfaceContainer,
          icon: Icon(Icons.keyboard_arrow_down_rounded,
              size: 16, color: context.palette.onSurfaceVariant),
          style: TextStyle(
            color: context.palette.onSurfaceVariant,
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
