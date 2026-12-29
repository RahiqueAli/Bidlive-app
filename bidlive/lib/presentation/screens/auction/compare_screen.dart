import 'dart:async';

import '../../widgets/lot_image.dart';
import 'package:flutter/material.dart';
import 'package:bidlive/core/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/utils/bid_rules.dart';
import '../../../domain/entities/auction_entity.dart';
import '../../providers/app_providers.dart';
import '../../widgets/countdown_timer.dart';

const _limit = 3;

// Keep IDs, never copies of the prices. Sign-out clears the last comparison.
final _lastCompared = StateProvider<List<String>>((ref) {
  ref.watch(authStateProvider.select((user) => user.value?.uid));
  return const [];
});

// Re-evaluate at the next deadline even between scheduler broadcasts.
final _catalog = Provider.autoDispose<AsyncValue<List<AuctionEntity>>>((ref) {
  final feed = ref.watch(liveAuctionsProvider('All'));
  return feed.whenData((all) {
    final now = DateTime.now();
    final lots = all
        .where((lot) => lot.isLive && lot.endTime.isAfter(now))
        .toList()
      ..sort((a, b) => a.endTime.compareTo(b.endTime));
    if (lots.isNotEmpty) {
      final timer =
          Timer(lots.first.endTime.difference(now), ref.invalidateSelf);
      ref.onDispose(timer.cancel);
    }
    return lots;
  });
});

class CompareScreen extends ConsumerStatefulWidget {
  final bool watchlistOnly;
  final String? initialId;
  const CompareScreen({super.key, this.watchlistOnly = false, this.initialId});

  @override
  ConsumerState<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends ConsumerState<CompareScreen> {
  late bool _savedOnly;
  late bool _editing;
  late List<String> _ids;
  bool _differences = false;
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _savedOnly = widget.watchlistOnly;
    _ids = [...ref.read(_lastCompared)];
    _editing = _savedOnly || _ids.length < 2 || widget.initialId != null;
    final seed = widget.initialId;
    if (seed != null && !_ids.contains(seed)) {
      _ids = [seed, ..._ids].take(_limit).toList();
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final live = ref.watch(_catalog);
    final currency = ref.watch(currencyProvider);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: context.palette.surface,
        surfaceTintColor: Colors.transparent,
        leading: BackButton(
            onPressed: () =>
                context.canPop() ? context.pop() : context.go('/')),
        titleSpacing: 0,
        title: const Text('Compare lots',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        actions: [
          TextButton(
            onPressed: () => ref.read(currencyProvider.notifier).toggle(),
            child: Text(currency == AppCurrency.usd ? '\$ USD' : '₹ INR'),
          ),
          IconButton(
              tooltip: 'Refresh lots',
              onPressed: () => ref.invalidate(liveAuctionsProvider('All')),
              icon: const Icon(Icons.refresh_rounded)),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Center(
            child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: live.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => Center(
                child: FilledButton.icon(
              onPressed: () => ref.invalidate(liveAuctionsProvider('All')),
              icon: const Icon(Icons.refresh),
              label: const Text('Retry loading lots'),
            )),
            data: (lots) {
              final byId = {for (final lot in lots) lot.auctionId: lot};
              final selected = _ids
                  .map((id) => byId[id])
                  .whereType<AuctionEntity>()
                  .toList();
              final missing = selected.length != _ids.length;
              if (!_editing && selected.length >= 2) {
                return _Comparison(
                  lots: selected,
                  currency: currency,
                  differences: _differences,
                  missing: missing,
                  onChange: (value) => setState(() => _differences = value),
                  onEdit: () => setState(() {
                    _editing = true;
                    _savedOnly = false;
                    _search.clear();
                  }),
                );
              }
              final watched = ref.watch(watchlistProvider);
              final saved =
                  watched.valueOrNull?.map((a) => a.auctionId).toSet() ??
                      <String>{};
              final query = _search.text.trim().toLowerCase();
              final filtered = lots
                  .where((lot) =>
                      (!_savedOnly || saved.contains(lot.auctionId)) &&
                      '${lot.title} ${lot.category} ${lot.sellerName}'
                          .toLowerCase()
                          .contains(query))
                  .toList();
              final active = selected.map((a) => a.auctionId).toList();
              void toggle(String id) {
                final next = [...active];
                if (!next.remove(id)) {
                  if (next.length == _limit) {
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(const SnackBar(
                          content: Text('Remove a lot to choose another.')));
                    return;
                  }
                  next.add(id);
                }
                setState(() {
                  _editing = true;
                  _ids = next;
                });
              }

              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: _search,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: context.palette.surfaceContainerLow,
                          hintText: 'Search lots, categories or sellers',
                          hintStyle: TextStyle(
                              color: context.palette.onSurfaceVariant,
                              fontSize: 14),
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: query.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Clear search',
                                  icon: const Icon(Icons.close),
                                  onPressed: () => setState(_search.clear)),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(
                                  color: context.palette.outlineVariant)),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(spacing: 8, children: [
                        for (final savedTab in [false, true])
                          ChoiceChip(
                            label:
                                Text(savedTab ? 'Watchlist' : 'All live lots'),
                            selected: _savedOnly == savedTab,
                            onSelected: (_) =>
                                setState(() => _savedOnly = savedTab),
                          ),
                      ]),
                      if (missing) const _MissingNotice(),
                      const SizedBox(height: 10),
                      Expanded(
                          child: _savedOnly && watched.isLoading
                              ? const Center(child: CircularProgressIndicator())
                              : filtered.isEmpty
                                  ? Center(
                                      child: Text(
                                          query.isNotEmpty
                                              ? 'No matching lots. Try another search.'
                                              : _savedOnly
                                                  ? 'No live lots in your watchlist.'
                                                  : 'No live auctions right now.',
                                          style: TextStyle(
                                              color: context
                                                  .palette.onSurfaceVariant)))
                                  : GridView.builder(
                                      gridDelegate:
                                          const SliverGridDelegateWithMaxCrossAxisExtent(
                                              maxCrossAxisExtent: 530,
                                              mainAxisExtent: 112,
                                              mainAxisSpacing: 10,
                                              crossAxisSpacing: 10),
                                      itemCount: filtered.length,
                                      itemBuilder: (context, index) {
                                        final lot = filtered[index];
                                        final checked =
                                            active.contains(lot.auctionId);
                                        return _Choice(
                                            lot: lot,
                                            currency: currency,
                                            checked: checked,
                                            onTap: () => toggle(lot.auctionId));
                                      },
                                    )),
                      const SizedBox(height: 10),
                      if (selected.isNotEmpty)
                        SizedBox(
                            height: 48,
                            child: ListView(
                              scrollDirection: Axis.horizontal,
                              children: [
                                for (final lot in selected)
                                  Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: InputChip(
                                        label: ConstrainedBox(
                                            constraints: const BoxConstraints(
                                                maxWidth: 140),
                                            child: Text(lot.title,
                                                overflow:
                                                    TextOverflow.ellipsis)),
                                        onDeleted: () => toggle(lot.auctionId),
                                        deleteButtonTooltipMessage:
                                            'Remove ${lot.title}',
                                      )),
                              ],
                            )),
                      Row(children: [
                        Text('${selected.length} / $_limit selected',
                            style: TextStyle(
                                color: context.palette.onSurfaceVariant)),
                        const Spacer(),
                        FilledButton.icon(
                          onPressed: selected.length < 2
                              ? null
                              : () {
                                  ref.read(_lastCompared.notifier).state =
                                      active;
                                  setState(() {
                                    _ids = active;
                                    _editing = false;
                                  });
                                },
                          icon: const Icon(Icons.compare_arrows_rounded),
                          label: Text(selected.length < 2
                              ? 'Select 2 or 3'
                              : 'Compare ${selected.length} lots'),
                        ),
                      ]),
                    ]),
              );
            },
          ),
        )),
      ),
    );
  }
}

class _MissingNotice extends StatelessWidget {
  const _MissingNotice();
  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.symmetric(vertical: 6),
        child: Text('A selected lot is no longer live and has been left out.',
            style: TextStyle(color: context.palette.onSurfaceVariant)),
      );
}

class _Photo extends StatelessWidget {
  final AuctionEntity lot;
  const _Photo(this.lot);

  @override
  Widget build(BuildContext context) {
    final fallback = ColoredBox(
        color: context.palette.surfaceContainerHigh,
        child: Center(
            child: Icon(Icons.gavel_rounded, color: context.palette.primary)));
    return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: lot.thumbnailUrl.isEmpty
            ? fallback
            : LotImage(
                imageUrl: lot.thumbnailUrl,
                fit: BoxFit.cover,
                placeholder: (_, __) => fallback,
                errorWidget: (_, __, ___) => fallback,
              ));
  }
}

String _money(double value, AppCurrency currency) =>
    formatBidPrice(value, currency,
        decimalDigits: value == value.roundToDouble() ? 0 : 2);

class _Choice extends StatelessWidget {
  final AuctionEntity lot;
  final AppCurrency currency;
  final bool checked;
  final VoidCallback onTap;
  const _Choice(
      {required this.lot,
      required this.currency,
      required this.checked,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
        checked: checked,
        child: Material(
          color: checked
              ? context.palette.primaryContainer
              : context.palette.surfaceContainerLow,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(
                  color: checked
                      ? context.palette.primary
                      : context.palette.outlineVariant)),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Padding(
                padding: const EdgeInsets.all(10),
                child: Row(children: [
                  SizedBox(width: 78, height: 90, child: _Photo(lot)),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                        Text(lot.category,
                            style: TextStyle(
                                color: context.palette.onSurfaceVariant,
                                fontSize: 12),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                        Text(lot.title,
                            style: const TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w600),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 4),
                        Text(_money(lot.currentBid, currency),
                            style: TextStyle(
                                color: context.palette.primary,
                                fontWeight: FontWeight.w700),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                      ])),
                  const SizedBox(width: 6),
                  Icon(
                      checked
                          ? Icons.check_circle_rounded
                          : Icons.add_circle_outline_rounded,
                      color: checked
                          ? context.palette.primary
                          : context.palette.onSurfaceVariant),
                ])),
          ),
        ));
  }
}

class _Comparison extends StatelessWidget {
  final List<AuctionEntity> lots;
  final AppCurrency currency;
  final bool differences, missing;
  final ValueChanged<bool> onChange;
  final VoidCallback onEdit;

  const _Comparison({
    required this.lots,
    required this.currency,
    required this.differences,
    required this.onChange,
    required this.onEdit,
    required this.missing,
  });

  @override
  Widget build(BuildContext context) {
    final minBid =
        lots.map((a) => a.currentBid).reduce((a, b) => a < b ? a : b);
    final singleLow = lots.where((a) => a.currentBid == minBid).length == 1;
    final specs = {for (final a in lots) ...a.specifications.keys};
    final date = DateFormat('MMM d, HH:mm');
    final rows = <(String, IconData, String Function(AuctionEntity))>[
      (
        'Next suggested bid',
        Icons.trending_up_rounded,
        (a) => _money(BidRules.minimumNextBid(a.currentBid), currency)
      ),
      ('Bid count', Icons.gavel_rounded, (a) => '${a.bidCount}'),
      (
        'Starting price',
        Icons.flag_outlined,
        (a) => _money(a.startingBid, currency)
      ),
      (
        'Buy it now',
        Icons.local_offer_outlined,
        (a) =>
            a.buyItNowPrice == null ? '—' : _money(a.buyItNowPrice!, currency)
      ),
      (
        'Reserve',
        Icons.shield_outlined,
        (a) => a.reservePrice == null
            ? 'No reserve'
            : a.reserveMet
                ? 'Met'
                : 'Not met'
      ),
      (
        'Closes · local time',
        Icons.event_outlined,
        (a) => date.format(a.endTime.toLocal())
      ),
      ('Condition', Icons.verified_outlined, (a) => a.conditionLabel),
      (
        'Location',
        Icons.location_on_outlined,
        (a) => a.location?.trim().isNotEmpty == true ? a.location! : '—'
      ),
      ('Seller', Icons.person_outline_rounded, (a) => a.sellerName),
      for (final key in specs)
        (key, Icons.tune_rounded, (a) => a.specifications[key] ?? '—'),
    ];
    final compact = MediaQuery.sizeOf(context).width < 760;
    final pad = compact ? 6.0 : 16.0;
    Widget cells(String label, IconData icon, List<Widget> values,
        {bool tinted = false}) {
      final caption = Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 16, color: context.palette.onSurfaceVariant),
        const SizedBox(width: 7),
        Flexible(
            child: Text(label,
                style: TextStyle(
                    color: context.palette.onSurfaceVariant, fontSize: 13))),
      ]);
      return Container(
        decoration: BoxDecoration(
          color: tinted ? context.palette.primaryContainer : null,
          border:
              Border(top: BorderSide(color: context.palette.outlineVariant)),
        ),
        padding: EdgeInsets.symmetric(vertical: compact ? 10 : 13),
        child: Column(children: [
          if (compact)
            Padding(padding: const EdgeInsets.only(bottom: 6), child: caption),
          Row(children: [
            if (!compact)
              SizedBox(
                  width: 185,
                  child: Padding(
                      padding: EdgeInsets.only(left: pad), child: caption)),
            for (final value in values)
              Expanded(
                  child: Padding(
                padding: EdgeInsets.symmetric(horizontal: pad),
                child: Align(
                    alignment:
                        compact ? Alignment.center : Alignment.centerLeft,
                    child: value),
              )),
          ]),
        ]),
      );
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(compact ? 8 : 20, 8, compact ? 8 : 20, 32),
      children: [
        if (missing) const _MissingNotice(),
        Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Switch(
                      value: differences,
                      onChanged: onChange,
                      activeThumbColor: context.palette.primary),
                  const SizedBox(width: 4),
                  const Text('Differences only',
                      style: TextStyle(fontSize: 13)),
                ]),
                FilledButton.icon(
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Edit lots')),
              ],
            )),
        Container(
          decoration: BoxDecoration(
              color: context.palette.surfaceContainerLow,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: context.palette.outlineVariant)),
          clipBehavior: Clip.antiAlias,
          child: Column(children: [
            Padding(
                padding: EdgeInsets.symmetric(vertical: pad),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!compact)
                      SizedBox(
                          width: 185,
                          child: Padding(
                              padding: const EdgeInsets.all(18),
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(Icons.compare_arrows_rounded,
                                        color: context.palette.primary,
                                        size: 34),
                                    const SizedBox(height: 12),
                                    Text('${lots.length} live lots',
                                        style: const TextStyle(
                                            fontSize: 20,
                                            fontWeight: FontWeight.bold)),
                                    const SizedBox(height: 6),
                                    Text(
                                        'Prices in ${currency.name.toUpperCase()}',
                                        style: TextStyle(
                                            color: context
                                                .palette.onSurfaceVariant)),
                                  ]))),
                    for (final lot in lots)
                      Expanded(
                          child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: pad),
                        child: InkWell(
                          onTap: () =>
                              context.push('/auction/${lot.auctionId}'),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                AspectRatio(
                                    aspectRatio: compact ? 1.25 : 1.85,
                                    child:
                                        Stack(fit: StackFit.expand, children: [
                                      _Photo(lot),
                                      Positioned(
                                          right: 6,
                                          top: 6,
                                          child: Container(
                                            decoration: const BoxDecoration(
                                                color: Color(0xcc100e17),
                                                shape: BoxShape.circle),
                                            padding: const EdgeInsets.all(5),
                                            child: const Icon(
                                                Icons.north_east_rounded,
                                                size: 16,
                                                color: Colors.white),
                                          )),
                                    ])),
                                const SizedBox(height: 10),
                                Text(lot.category,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        color: context.palette.primary,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600)),
                                const SizedBox(height: 3),
                                Tooltip(
                                    message: lot.title,
                                    child: Text(lot.title,
                                        maxLines: compact ? 3 : 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            height: 1.28,
                                            fontSize: compact ? 14 : 17))),
                              ]),
                        ),
                      )),
                  ],
                )),
            cells(
                'Current bid',
                Icons.payments_outlined,
                [
                  for (final lot in lots)
                    Column(
                        crossAxisAlignment: compact
                            ? CrossAxisAlignment.center
                            : CrossAxisAlignment.start,
                        children: [
                          FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(_money(lot.currentBid, currency),
                                  style: TextStyle(
                                      fontSize: compact ? 19 : 25,
                                      fontWeight: FontWeight.bold,
                                      color:
                                          singleLow && lot.currentBid == minBid
                                              ? context.palette.secondary
                                              : context.palette.onSurface))),
                          if (singleLow && lot.currentBid == minBid)
                            Text('Lowest bid',
                                style: TextStyle(
                                    color: context.palette.secondary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600)),
                        ]),
                ],
                tinted: true),
            cells('Time left', Icons.schedule_rounded, [
              for (final lot in lots)
                CountdownTimer(
                    endTime: lot.endTime,
                    compact: true,
                    style: const TextStyle(fontSize: 14)),
            ]),
            for (final row in rows)
              if (!differences || lots.map(row.$3).toSet().length > 1)
                cells(row.$1, row.$2, [
                  for (final lot in lots)
                    Text(row.$3(lot),
                        textAlign: compact ? TextAlign.center : TextAlign.start,
                        style: TextStyle(
                            fontSize: compact ? 13 : 15,
                            fontWeight: FontWeight.w500)),
                ]),
            cells('Details', Icons.open_in_new, [
              for (final lot in lots)
                TextButton(
                  onPressed: () => context.push('/auction/${lot.auctionId}'),
                  child: const Text('View lot'),
                ),
            ]),
          ]),
        ),
      ],
    );
  }
}
