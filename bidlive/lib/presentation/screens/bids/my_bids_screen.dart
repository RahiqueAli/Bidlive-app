// lib/presentation/screens/bids/my_bids_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../domain/entities/auction_entity.dart';
import '../../providers/app_providers.dart';
import '../../widgets/auction_card.dart';
import 'bid_activity.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/loading_overlay.dart';
import 'package:go_router/go_router.dart';

class MyBidsScreen extends ConsumerWidget {
  const MyBidsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider).value;
    if (user == null) return const Center(child: CircularProgressIndicator());

    final bidsAsync = ref.watch(userBidAuctionsProvider(user.uid));

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('My Bids'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Active'),
              Tab(text: 'Won'),
              Tab(text: 'Lost'),
            ],
          ),
        ),
        body: bidsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (auctions) {
            final active = auctions.where((a) => a.isLive).toList();
            final won = auctions
                .where((a) => a.hasEnded && a.currentBidderId == user.uid)
                .toList();
            final lost = auctions
                .where((a) =>
                    a.hasEnded && a.currentBidderId != user.uid)
                .toList();

            return TabBarView(
              children: [
                _BidList(auctions: active, emptyMessage: 'No active bids'),
                _BidList(auctions: won, emptyMessage: 'No won auctions yet'),
                _BidList(auctions: lost, emptyMessage: 'No lost auctions'),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _BidList extends StatelessWidget {
  final List<AuctionEntity> auctions;
  final String emptyMessage;

  const _BidList({required this.auctions, required this.emptyMessage});

  @override
  Widget build(BuildContext context) {
    if (auctions.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.gavel, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            Text(emptyMessage, style: Theme.of(context).textTheme.bodyLarge),
          ],
        ),
      );
    }
    return GridView.builder(
      padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.paddingOf(context).bottom + 16),
      gridDelegate: AuctionCard.grid(context),
      itemCount: auctions.length,
      itemBuilder: (_, i) => AuctionCard(auction: auctions[i], index: i),
    );
  }
}

// ─── MY AUCTIONS (SELLER) ────────────────────────────────────────────────────

class MyAuctionsScreen extends ConsumerWidget {
  const MyAuctionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider).value;
    if (user == null) return const Center(child: CircularProgressIndicator());

    final auctionsAsync = ref.watch(sellerAuctionsProvider(user.uid));

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('My Auctions'),
          bottom: const TabBar(
            tabs: [Tab(text: 'Active'), Tab(text: 'Scheduled'), Tab(text: 'Ended')],
          ),
        ),
        body: auctionsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (auctions) {
            final active = auctions.where((a) => a.isLive).toList();
            final scheduled = auctions.where((a) => a.isScheduled).toList();
            final ended = auctions.where((a) => a.hasEnded).toList();
            return TabBarView(
              children: [
                _BidList(auctions: active, emptyMessage: 'No active auctions'),
                _BidList(auctions: scheduled, emptyMessage: 'No scheduled auctions'),
                _BidList(auctions: ended, emptyMessage: 'No ended auctions'),
              ],
            );
          },
        ),
      ),
    );
  }
}

// ─── NOTIFICATIONS ───────────────────────────────────────────────────────────

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Alerts'),
          actions: const [_AlertActions()],
          bottom: const TabBar(tabs: [
            Tab(text: 'My alerts'),
            Tab(text: 'Bid activity'),
          ]),
        ),
        body: const TabBarView(children: [_PersonalAlerts(), BidActivity()]),
      ),
    );
  }
}

class _AlertActions extends ConsumerWidget {
  const _AlertActions();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tabs = DefaultTabController.of(context);
    final user = ref.watch(currentUserProvider).value;
    return ListenableBuilder(listenable: tabs, builder: (context, _) {
      if (tabs.index == 1) {
        return IconButton(
          tooltip: 'Refresh bid activity',
          icon: const Icon(Icons.refresh_rounded),
          onPressed: () => ref.invalidate(bidActivityProvider),
        );
      }
      return TextButton(
        onPressed: user == null ? null : () =>
            ref.read(userRepositoryProvider).markAllNotificationsRead(user.uid),
        child: const Text('Mark all read'),
      );
    });
  }
}

class _PersonalAlerts extends ConsumerWidget {
  const _PersonalAlerts();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(userNotificationsProvider).when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (notifications) {
          if (notifications.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.notifications_off_outlined, size: 64, color: Colors.grey),
                  const SizedBox(height: 16),
                  Text('No notifications yet',
                      style: Theme.of(context).textTheme.bodyLarge),
                  const SizedBox(height: 8),
                  Text('Place a bid to get started!',
                      style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            );
          }
          return ListView.builder(
            padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.paddingOf(context).bottom + 16),
            itemCount: notifications.length,
            itemBuilder: (_, i) {
              final n = notifications[i];
              IconData icon;
              Color color;
              switch (n.type.toString()) {
                case 'NotificationType.auctionWon':
                  icon = Icons.emoji_events;
                  color = AppTheme.success;
                  break;
                case 'NotificationType.outbid':
                  icon = Icons.gavel;
                  color = AppTheme.error;
                  break;
                case 'NotificationType.endingSoon':
                  icon = Icons.schedule;
                  color = AppTheme.warning;
                  break;
                default:
                  icon = Icons.notifications;
                  color = context.palette.primary;
              }
              final ago = DateTime.now().difference(n.timestamp);
              String timeStr;
              if (ago.inMinutes < 60) {
                timeStr = '${ago.inMinutes}m ago';
              } else if (ago.inHours < 24) {
                timeStr = '${ago.inHours}h ago';
              } else {
                timeStr = '${ago.inDays}d ago';
              }
              return Dismissible(
                key: Key(n.notificationId),
                direction: DismissDirection.endToStart,
                onDismissed: (_) {
                  ref.read(userRepositoryProvider).markNotificationRead(n.notificationId);
                },
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 20),
                  color: Colors.red,
                  child: const Icon(Icons.delete, color: Colors.white),
                ),
                child: _NotificationTile(
                  icon: icon,
                  color: color,
                  title: n.title,
                  subtitle: n.subtitle,
                  isRead: n.isRead,
                  time: timeStr,
                ),
              );
            },
          );
        },
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title, subtitle, time;
  final bool isRead;

  const _NotificationTile({
    required this.icon, required this.color, required this.title,
    required this.subtitle, required this.isRead, required this.time,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isRead
            ? Theme.of(context).cardTheme.color
            : color.withOpacity(0.06),
        borderRadius: BorderRadius.circular(12),
        border: isRead ? null : Border.all(color: color.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          Container(
            width: 44, height: 44,
            decoration: BoxDecoration(color: color.withOpacity(0.15), shape: BoxShape.circle),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(subtitle, style: Theme.of(context).textTheme.bodySmall,
                    maxLines: 2, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(time, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

// ─── PROFILE ─────────────────────────────────────────────────────────────────

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider).value;
    final isDark = ref.watch(themeModeProvider);
    final currency = ref.watch(currencyProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          IconButton(
            icon: Icon(isDark ? Icons.light_mode : Icons.dark_mode),
            onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.paddingOf(context).bottom + 20),
        children: [
          // Avatar + name
          Center(
            child: Column(
              children: [
                CircleAvatar(
                  radius: 48,
                  backgroundImage: user?.avatarUrl != null
                      ? NetworkImage(user!.avatarUrl!) : null,
                  backgroundColor: AppTheme.brand,
                  child: user?.avatarUrl == null
                      ? Text(user?.name.substring(0, 1).toUpperCase() ?? 'U',
                          style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w700))
                      : null,
                ),
                const SizedBox(height: 12),
                Text(user?.name ?? 'User',
                    style: Theme.of(context).textTheme.headlineMedium),
                Text(user?.email ?? '',
                    style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.star, color: Colors.amber, size: 18),
                    const SizedBox(width: 4),
                    Text('${user?.rating.toStringAsFixed(1) ?? '0.0'} (${user?.reviewCount ?? 0} reviews)',
                        style: Theme.of(context).textTheme.bodyMedium),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Stats
          Row(
            children: [
              Expanded(child: _StatCard(label: 'Wallet Balance',
                  value: formatBidPrice(user?.walletBalance ?? 0, currency),
                  icon: Icons.account_balance_wallet_outlined,
                  color: AppTheme.success)),
              const SizedBox(width: 12),
              Expanded(child: _StatCard(label: 'Role',
                  value: (user?.role.name ?? 'bidder').toUpperCase(),
                  icon: Icons.badge_outlined,
                  color: context.palette.primary)),
            ],
          ),
          const SizedBox(height: 20),

          _MenuSection('Account', [
            _MenuItem(icon: Icons.person_outline, label: 'Edit Profile',
                onTap: () => context.push('/edit-profile')),
            _MenuItem(icon: Icons.favorite_outline, label: 'Watchlist',
                onTap: () => context.push('/watchlist')),
            _MenuItem(icon: Icons.account_balance_wallet_outlined, label: 'Wallet & Payments',
                onTap: () => context.push('/wallet')),
            _MenuItem(icon: Icons.gavel_outlined, label: 'My Auctions',
                onTap: () => context.push('/my-auctions')),
          ]),
          const SizedBox(height: 16),

          _MenuSection('Settings', [
            _MenuItem(
              icon: Icons.currency_exchange_rounded,
              label: 'Currency',
              trailing: SegmentedButton<AppCurrency>(
                segments: const [
                  ButtonSegment(value: AppCurrency.usd, label: Text('\$ USD')),
                  ButtonSegment(value: AppCurrency.inr, label: Text('₹ INR')),
                ],
                selected: {currency},
                onSelectionChanged: (s) =>
                    ref.read(currencyProvider.notifier).setCurrency(s.first),
                style: ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ),
            _MenuItem(icon: Icons.notifications_outlined, label: 'Notifications',
                trailing: Switch(
                  value: ref.watch(notificationsEnabledProvider),
                  onChanged: (v) => ref
                      .read(notificationsEnabledProvider.notifier)
                      .toggle(v),
                  activeColor: AppTheme.brand,
                )),
            _MenuItem(icon: isDark ? Icons.light_mode : Icons.dark_mode,
                label: isDark ? 'Light Mode' : 'Dark Mode',
                onTap: () => ref.read(themeModeProvider.notifier).toggle()),
          ]),
          const SizedBox(height: 16),

          _MenuSection('Support', [
            _MenuItem(
              icon: Icons.help_outline,
              label: 'Help & FAQ',
              onTap: () => _showInfoSheet(
                context,
                'Help & FAQ',
                '• How do I place a bid?\nUse verified wallet funds for real bids. Demo bids require no payment.\n\n'
                '• What is Auto-Bid?\nSet a maximum limit and BidLive automatically counter-bids for you in \$1 increments.\n\n'
                '• How does Buy Now work?\nPurchase an item immediately at the Buy It Now price using your wallet balance.',
              ),
            ),
            _MenuItem(
              icon: Icons.privacy_tip_outlined,
              label: 'Privacy Policy',
              onTap: () => _showInfoSheet(
                context,
                'Privacy Policy',
                'Instant Demo saves activity in this app or browser only. Signing in does not publish it. '
                'Real accounts use the shared marketplace. Listings, bids and display names can be visible to others.',
              ),
            ),
          ]),
          const SizedBox(height: 16),

          OutlinedButton.icon(
            onPressed: () async {
              await ref.read(authRepositoryProvider).signOut();
            },
            icon: const Icon(Icons.logout, color: AppTheme.error),
            label: const Text('Sign Out', style: TextStyle(color: AppTheme.error)),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppTheme.error),
              minimumSize: const Size.fromHeight(50),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label, value;
  final IconData icon;
  final Color color;
  const _StatCard({required this.label, required this.value, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 8),
          Text(value, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: color)),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _MenuSection extends StatelessWidget {
  final String title;
  final List<_MenuItem> items;
  const _MenuSection(this.title, this.items);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8, left: 4),
          child: Text(title, style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(fontWeight: FontWeight.w700, letterSpacing: 1)),
        ),
        Container(
          decoration: BoxDecoration(
            color: Theme.of(context).cardTheme.color,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: items.asMap().entries.map((e) => Column(
              children: [
                e.value,
                if (e.key < items.length - 1)
                  const Divider(height: 1, indent: 52),
              ],
            )).toList(),
          ),
        ),
      ],
    );
  }
}

class _MenuItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Widget? trailing;
  const _MenuItem({required this.icon, required this.label, this.onTap, this.trailing});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, size: 22),
      title: Text(label, style: Theme.of(context).textTheme.bodyLarge),
      trailing: trailing ?? (onTap != null ? const Icon(Icons.chevron_right, size: 18, color: Colors.grey) : null),
      onTap: onTap,
    );
  }
}

void _showInfoSheet(BuildContext context, String title, String content) {
  showModalBottomSheet(
    context: context,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 12),
          Text(content, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
          ),
        ],
      ),
    ),
  );
}

// ─── WATCHLIST ───────────────────────────────────────────────────────────────

class WatchlistScreen extends ConsumerWidget {
  const WatchlistScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final watchlistAsync = ref.watch(watchlistProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Watchlist'),
        actions: [
          TextButton.icon(
            onPressed: () => context.push('/compare?from=watchlist'),
            icon: const Icon(Icons.compare_arrows_rounded),
            label: const Text('Compare'),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(watchlistProvider),
        child: watchlistAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (auctions) => _BidList(
            auctions: auctions,
            emptyMessage: 'No saved auctions yet',
          ),
        ),
      ),
    );
  }
}

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(currentUserProvider).value;
    _nameCtrl = TextEditingController(text: user?.name ?? '');
    _phoneCtrl = TextEditingController(text: user?.phone ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose(); _phoneCtrl.dispose(); super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    final result = await ref.read(authRepositoryProvider).updateProfile(
      name: _nameCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
    );

    setState(() => _isLoading = false);
    result.fold(
      (f) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(f.message), backgroundColor: AppTheme.error)),
      (_) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile updated'),
              backgroundColor: AppTheme.success));
        context.pop();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return LoadingOverlay(
      isLoading: _isLoading,
      child: Scaffold(
        appBar: AppBar(title: const Text('Edit Profile'),
            actions: [TextButton(onPressed: _save, child: const Text('Save'))]),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Center(
                child: Stack(
                  children: [
                    const CircleAvatar(radius: 52, child: Icon(Icons.person, size: 48)),
                    Positioned(
                      bottom: 0, right: 0,
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: const BoxDecoration(
                            color: AppTheme.brand, shape: BoxShape.circle),
                        child: const Icon(Icons.camera_alt, color: Colors.white, size: 16),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              CustomTextField(controller: _nameCtrl, label: 'Full name',
                  prefixIcon: Icons.person_outline,
                  validator: (v) => v == null || v.isEmpty ? 'Required' : null),
              const SizedBox(height: 16),
              CustomTextField(controller: _phoneCtrl, label: 'Phone number',
                  keyboardType: TextInputType.phone,
                  prefixIcon: Icons.phone_outlined),
              const SizedBox(height: 28),
              PrimaryButton(label: 'Save Changes', onPressed: _save, isFullWidth: true),
            ],
          ),
        ),
      ),
    );
  }
}
