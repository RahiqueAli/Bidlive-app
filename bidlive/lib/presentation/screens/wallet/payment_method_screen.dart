import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../providers/app_providers.dart';

class WalletScreen extends ConsumerWidget {
  const WalletScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider).value;
    final currency = ref.watch(currencyProvider);
    final demo = ref.watch(localMarketProvider) != null;
    final transactions = ref.watch(userTransactionsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Wallet'), actions: [
        const _CurrencySwitch(),
        IconButton(
            tooltip: 'Refresh wallet',
            icon: const Icon(Icons.refresh),
            onPressed: () {
              ref.invalidate(currentUserProvider);
              ref.invalidate(userTransactionsProvider);
            }),
      ]),
      body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(padding: const EdgeInsets.all(20), children: [
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                      colors: [AppTheme.brand, AppTheme.primaryDark],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(children: [
                        Icon(Icons.verified_user_outlined,
                            color: Colors.white, size: 18),
                        SizedBox(width: 8),
                        Text('Verified balance',
                            style: TextStyle(color: Colors.white)),
                      ]),
                      const SizedBox(height: 8),
                      FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                              user == null
                                  ? '—'
                                  : formatBidPrice(user.walletBalance, currency,
                                      decimalDigits: 2),
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 38,
                                  fontWeight: FontWeight.w800))),
                      const SizedBox(height: 14),
                      Text(
                          demo
                              ? 'Practice bids are free. Demo accounts cannot add or withdraw money.'
                              : 'Funds appear after payment verification. Withdrawals are unavailable.',
                          style: const TextStyle(
                              color: Colors.white, fontSize: 13)),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                          onPressed: user == null
                              ? null
                              : () => showModalBottomSheet(
                                  context: context,
                                  isScrollControlled: true,
                                  useSafeArea: true,
                                  showDragHandle: true,
                                  builder: (_) => const _AddFunds()),
                          style: FilledButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: AppTheme.primaryDark,
                              minimumSize: const Size(0, 46)),
                          icon: const Icon(Icons.add_rounded),
                          label: Text(demo ? 'Preview top-up' : 'Top up')),
                    ]),
              ),
              const SizedBox(height: 26),
              Text('Recent transactions',
                  style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 12),
              transactions.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, __) => const Text(
                    'Could not load transactions. Refresh to try again.'),
                data: (rows) => rows.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 44),
                        child: Column(children: [
                          Icon(Icons.receipt_long_outlined,
                              size: 42,
                              color: context.palette.onSurfaceVariant),
                          const SizedBox(height: 12),
                          const Text('No verified transactions yet'),
                        ]))
                    : Column(children: [
                        for (final row in rows)
                          Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Card(
                                  child: Padding(
                                      padding: const EdgeInsets.all(16),
                                      child: Row(children: [
                                        Expanded(
                                            child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                              Text(row.type,
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .titleMedium),
                                              Text(MaterialLocalizations.of(
                                                      context)
                                                  .formatMediumDate(
                                                      row.date.toLocal())),
                                            ])),
                                        const SizedBox(width: 8),
                                        Flexible(
                                            child: FittedBox(
                                                fit: BoxFit.scaleDown,
                                                child: Text(
                                                    (row.amount >
                                                                0
                                                            ? '+'
                                                            : '−') +
                                                        formatBidPrice(
                                                            row.amount.abs(),
                                                            currency,
                                                            decimalDigits: 2),
                                                    style:
                                                        TextStyle(
                                                            fontWeight:
                                                                FontWeight.bold,
                                                            color: row.amount > 0
                                                                ? context
                                                                    .palette
                                                                    .secondary
                                                                : context
                                                                    .palette
                                                                    .onSurface)))),
                                      ]))))
                      ]),
              ),
            ]),
          )),
    );
  }
}

class _CurrencySwitch extends ConsumerWidget {
  const _CurrencySwitch({this.onChange});
  final void Function(AppCurrency)? onChange;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currency = ref.watch(currencyProvider);
    return TextButton.icon(
        onPressed: () {
          ref.read(currencyProvider.notifier).toggle();
          onChange?.call(ref.read(currencyProvider));
        },
        icon: const Icon(Icons.currency_exchange, size: 17),
        label: Text('${currency.symbol} ${currency.name.toUpperCase()}'));
  }
}

class _AddFunds extends ConsumerStatefulWidget {
  const _AddFunds();
  @override
  ConsumerState<_AddFunds> createState() => _AddFundsState();
}

class _AddFundsState extends ConsumerState<_AddFunds> {
  final input = TextEditingController();
  ({Uri url, String id})? session;
  bool busy = false;
  String? message;

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> _checkout(AppCurrency currency, double amount) async {
    if (busy || ref.read(localMarketProvider) != null) return;
    setState(() {
      busy = true;
      message = null;
    });
    try {
      session = await ref.read(userRepositoryProvider).createCheckout(
          currency.name, (amount * currency.rate * 100).round());
    } catch (_) {
      message = 'Checkout is unavailable. No funds were added.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _check() async {
    if (busy || session == null || ref.read(localMarketProvider) != null)
      return;
    setState(() => busy = true);
    try {
      final paid =
          await ref.read(userRepositoryProvider).checkoutCredited(session!.id);
      if (!mounted) return;
      if (paid) {
        ref.invalidate(currentUserProvider);
        ref.invalidate(userTransactionsProvider);
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Payment verified. Wallet updated.')));
      } else {
        message = 'Payment not confirmed yet. Check again after paying.';
      }
    } catch (_) {
      message =
          'Unable to verify payment. Refresh your wallet before paying again.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = ref.watch(currencyProvider);
    final demo = ref.watch(localMarketProvider) != null;
    final amount = currency.parseUsd(input.text) ?? 0;
    final valid = amount >= 1 && amount <= 10000;
    return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 26),
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Expanded(
                    child: Text('Add funds',
                        style: Theme.of(context).textTheme.headlineMedium)),
                if (session == null && !busy)
                  _CurrencySwitch(onChange: (next) {
                    input.text = amount > 0 ? next.input(amount) : '';
                    setState(() => message = null);
                  }),
              ]),
              const SizedBox(height: 12),
              if (session == null) ...[
                TextField(
                    controller: input,
                    enabled: !busy,
                    autofocus: false,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() => message = null),
                    decoration: InputDecoration(
                        prefixText: '${currency.symbol} ',
                        hintText: '0.00',
                        labelText: 'Amount in ${currency.name.toUpperCase()}',
                        errorText: input.text.isEmpty || valid
                            ? null
                            : 'Enter ${currency.format(1)} to ${currency.format(10000)}')),
                const SizedBox(height: 12),
                Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [10, 25, 50, 100, 250]
                        .map((value) => ActionChip(
                            label: Text(currency.format(value)),
                            onPressed: busy
                                ? null
                                : () {
                                    input.text = currency.input(value);
                                    setState(() => message = null);
                                  }))
                        .toList()),
                const SizedBox(height: 12),
                if (currency == AppCurrency.inr)
                  Text(
                      '₹${currency.rate.toInt()} per USD. Amounts are rounded to the nearest US cent.'),
                if (demo)
                  const Text(
                      'Preview only. Sign in with a real account to pay.'),
                const SizedBox(height: 16),
                FilledButton(
                    onPressed: demo || busy || !valid
                        ? null
                        : () => _checkout(currency, amount),
                    child: Text(valid
                        ? 'Review payment · ${currency.format(amount)}'
                        : 'Review payment')),
              ] else ...[
                Text('Payment of ${currency.format(amount)}',
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                const Text(
                    'Pay on Stripe, then return here to check your balance. Opening checkout does not add funds.'),
                const SizedBox(height: 12),
                FilledButton.icon(
                    icon: const Icon(Icons.open_in_new),
                    label: const Text('Open Stripe Checkout'),
                    onPressed: busy
                        ? null
                        : () async {
                            try {
                              if (!await launchUrl(session!.url,
                                  mode: LaunchMode.externalApplication)) {
                                throw StateError('Could not open checkout');
                              }
                            } catch (_) {
                              if (mounted)
                                setState(() => message =
                                    'Could not open checkout. Check your browser settings.');
                            }
                          }),
                TextButton(
                    onPressed: busy ? null : _check,
                    child: const Text('Check payment status')),
              ],
              if (busy) const LinearProgressIndicator(),
              if (message != null)
                Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(message!)),
            ]));
  }
}
