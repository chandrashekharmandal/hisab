import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/util/dates.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../chrome.dart';
import '../forms/holder_forms.dart';
import '../vault/details.dart';
import '../widgets.dart';

class WealthScreen extends ConsumerStatefulWidget {
  const WealthScreen({super.key});

  @override
  ConsumerState<WealthScreen> createState() => _WealthScreenState();
}

class _WealthScreenState extends ConsumerState<WealthScreen> {
  int _tab = 0;

  void _add() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => switch (_tab) {
        0 => const BankFormScreen(),
        1 => const FundFormScreen(),
        _ => const StockFormScreen(),
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    final totals = ref.watch(totalsProvider);
    final funds = ref.watch(fundsProvider).value ?? const <Fund>[];
    final stocks = ref.watch(stocksProvider).value ?? const <Stock>[];
    final banks = ref.watch(banksProvider).value ?? const <Bank>[];
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
          children: [
            ScreenHeader(
              accent: tabAccents[2],
              eyebrow: 'Banks · funds · stocks',
              title: 'Wealth',
              actions: [
                HeaderPill(
                  accent: tabAccents[2],
                  onPressed: _add,
                  icon: Icons.add_rounded,
                  label: switch (_tab) {
                    0 => 'Bank',
                    1 => 'Fund',
                    _ => 'Stock',
                  },
                ),
              ],
            ),
            Gaps.h16,
            if (totals != null) _Summary(totals: totals),
            Gaps.h16,
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: 0, label: Text('Banks · ${banks.length}')),
                ButtonSegment(value: 1, label: Text('Funds · ${funds.length}')),
                ButtonSegment(value: 2, label: Text('Stocks · ${stocks.length}')),
              ],
              selected: {_tab},
              onSelectionChanged: (s) => setState(() => _tab = s.first),
            ),
            Gaps.h12,
            if (_tab == 0) ...[
              if (banks.isEmpty)
                EmptyHint(
                  icon: Icons.account_balance_rounded,
                  title: 'No bank accounts',
                  action: 'Add a bank account',
                  onAction: _add,
                )
              else
                Panel(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: Column(
                    children: [
                      for (final (i, b) in banks.indexed) ...[
                        if (i > 0) const Divider(indent: 68),
                        _BankTile(b, total: totals?.cash ?? 0),
                      ],
                    ],
                  ),
                ),
            ] else if (_tab == 1) ...[
              if (funds.isEmpty)
                EmptyHint(
                  icon: Icons.pie_chart_rounded,
                  title: 'No mutual funds',
                  action: 'Add a fund',
                  onAction: _add,
                )
              else
                Panel(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: Column(
                    children: [
                      for (final (i, f) in funds.indexed) ...[
                        if (i > 0) const Divider(indent: 68),
                        _FundTile(f),
                      ],
                    ],
                  ),
                ),
            ] else ...[
              if (stocks.isEmpty)
                EmptyHint(
                  icon: Icons.show_chart_rounded,
                  title: 'No stocks',
                  action: 'Add a stock',
                  onAction: _add,
                )
              else
                Panel(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: Column(
                    children: [
                      for (final (i, s) in stocks.indexed) ...[
                        if (i > 0) const Divider(indent: 68),
                        _StockTile(s, total: totals?.stocks ?? 0),
                      ],
                    ],
                  ),
                ),
            ],
            Gaps.h12,
            Text(
              _tab == 0 ? 'Bank SMS update these balances automatically. Tap a bank to edit it.' : 'Values are what you invested unless you set a current value. Edit an item to update it.',
              style: t.bodySmall?.copyWith(color: c.muted),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.totals});

  final Totals totals;

  @override
  Widget build(BuildContext context) {
    final c = HisabColors.of(context);
    final t = Theme.of(context).textTheme;
    final gain = totals.investments - totals.invested;
    final total = totals.total;
    final parts = [
      (label: 'Cash in banks', value: totals.cash, color: c.cash),
      (label: 'Mutual funds', value: totals.mutualFunds, color: c.funds),
      (label: 'Stocks', value: totals.stocks, color: c.stocks),
    ];
    return Panel(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Total wealth · banks + investments', style: t.labelLarge?.copyWith(color: c.muted)),
          Gaps.h8,
          HeroAmount(total, size: 32),
          if (gain != 0) ...[
            Gaps.h4,
            Row(
              children: [
                Icon(
                  gain > 0 ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                  size: 16,
                  color: gain > 0 ? c.income : c.expense,
                ),
                MoneyText(
                  gain,
                  plus: true,
                  paiseDigits: false,
                  color: gain > 0 ? c.income : c.expense,
                  style: t.labelLarge,
                ),
                Text(
                  '  on ${rupees(totals.invested, paiseDigits: false)} invested',
                  style: t.bodySmall?.copyWith(color: c.muted),
                ),
              ],
            ),
          ],
          Gaps.h16,
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: SizedBox(
              height: 10,
              child: total <= 0
                  ? ColoredBox(color: c.border)
                  : Row(
                      children: [
                        for (final (i, p) in parts.indexed)
                          if (p.value > 0)
                            Flexible(
                              flex: (p.value * 1000 ~/ total).clamp(1, 1000),
                              child: Container(
                                margin: EdgeInsets.only(left: i == 0 ? 0 : 2),
                                color: p.color,
                              ),
                            ),
                      ],
                    ),
            ),
          ),
          Gaps.h12,
          for (final p in parts)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: p.color,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  Gaps.w12,
                  Expanded(child: Text(p.label, style: t.bodyMedium)),
                  Text(
                    total <= 0 ? '—' : '${(p.value * 100 / total).toStringAsFixed(0)}%',
                    style: t.bodyMedium?.copyWith(color: c.muted),
                  ),
                  Gaps.w16,
                  SizedBox(
                    width: 110,
                    child: MoneyText(p.value, textAlign: TextAlign.right, style: t.titleSmall),
                  ),
                ],
              ),
            ),
          const Divider(height: 20),
          Row(
            children: [
              Expanded(child: Text('Stocks & MF', style: t.titleSmall)),
              MoneyText(totals.investments, style: t.titleSmall),
            ],
          ),
          if (totals.monthlySip > 0) ...[
            Gaps.h16,
            Material(
              color: c.funds.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => _setSipDayForAll(context),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Icon(Icons.autorenew_rounded, color: c.funds),
                      Gaps.w12,
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Monthly SIPs', style: t.titleSmall),
                            Text('Tap to set the SIP date', style: t.bodySmall),
                          ],
                        ),
                      ),
                      MoneyText(totals.monthlySip, paiseDigits: false, style: t.titleSmall),
                      Text(' /mo', style: t.bodySmall),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

Future<void> _setSipDayForAll(BuildContext context) async {
  final day = await showDialog<int>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('SIP date for all funds'),
      content: SizedBox(
        width: 300,
        child: GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
          children: [
            for (var d = 1; d <= 28; d++)
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => Navigator.pop(ctx, d),
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Theme.of(ctx).colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text('$d'),
                ),
              ),
          ],
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel'))],
    ),
  );
  if (day == null || !context.mounted) return;
  await ProviderScope.containerOf(context).read(ledgerProvider).setSipDayForAll(day);
  if (context.mounted) {
    showSnack(context, 'SIP date set to $day for all funds. Each fund can still have its own.');
  }
}

class _BankTile extends StatelessWidget {
  const _BankTile(this.b, {required this.total});

  final Bank b;
  final int total;

  @override
  Widget build(BuildContext context) {
    final c = HisabColors.of(context);
    final t = Theme.of(context).textTheme;
    final share = total <= 0 ? 0.0 : b.balance / total;
    return ListTile(
      onTap: () =>
          Navigator.of(context)
              .push(MaterialPageRoute<void>(builder: (_) => BankDetailScreen(bankId: b.id))),
      leading: BankAvatar(b.name, size: 42),
      title: Text(b.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.titleSmall),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          children: [
            Expanded(
              child: Meter(fraction: share, color: c.cash, height: 4),
            ),
            Gaps.w8,
            Text(
              '${(share * 100).toStringAsFixed(0)}%'
              '${b.accountNumber.isEmpty ? '' : ' · ${maskTail(b.accountNumber)}'}',
              style: t.labelSmall?.copyWith(color: c.muted),
            ),
          ],
        ),
      ),
      trailing: MoneyText(b.balance, style: t.titleSmall),
    );
  }
}

class _FundTile extends ConsumerWidget {
  const _FundTile(this.f);

  final Fund f;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = HisabColors.of(context);
    final t = Theme.of(context).textTheme;
    final value = f.currentValue ?? f.invested;
    final day = f.sipDay;
    final paidThisMonth = f.lastSipMonth == YearMonth.now().toApi();
    final sipLine = f.sip <= 0
        ? 'No SIP'
        : '${rupees(f.sip, paiseDigits: false)}/mo · ${day == null ? 'SIP day not set' : sipNextLabel(day, paidThisMonth: paidThisMonth)}';
    return ListTile(
      onTap: () =>
          Navigator.of(context)
              .push(MaterialPageRoute<void>(builder: (_) => FundFormScreen(existing: f))),
      leading: IconBubble(Icons.pie_chart_rounded, color: c.funds),
      title: Text(f.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: t.titleSmall),
      subtitle: Text(sipLine, style: t.bodySmall?.copyWith(color: c.muted)),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          MoneyText(value, paiseDigits: false, style: t.titleSmall),
          if (f.currentValue != null && f.currentValue != f.invested)
            MoneyText(
              f.currentValue! - f.invested,
              plus: true,
              paiseDigits: false,
              style: t.labelSmall,
              color: f.currentValue! > f.invested ? c.income : c.expense,
            ),
        ],
      ),
    );
  }
}

class _StockTile extends StatelessWidget {
  const _StockTile(this.s, {required this.total});

  final Stock s;
  final int total;

  @override
  Widget build(BuildContext context) {
    final c = HisabColors.of(context);
    final t = Theme.of(context).textTheme;
    final value = s.currentValue ?? s.invested;
    final share = total <= 0 ? 0.0 : value / total;
    return ListTile(
      onTap: () =>
          Navigator.of(context)
              .push(MaterialPageRoute<void>(builder: (_) => StockFormScreen(existing: s))),
      leading: IconBubble(Icons.show_chart_rounded, color: c.stocks),
      title: Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.titleSmall),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          children: [
            Expanded(
              child: Meter(fraction: share, color: c.stocks, height: 4),
            ),
            Gaps.w8,
            Text(
              '${(share * 100).toStringAsFixed(0)}%${s.quantity == null ? '' : ' · ${s.quantity} qty'}',
              style: t.labelSmall?.copyWith(color: c.muted),
            ),
          ],
        ),
      ),
      trailing: MoneyText(value, style: t.titleSmall),
    );
  }
}

/// "next 2 Dec" — this month's instalment counts as done once it's added.
String sipNextLabel(int day, {required bool paidThisMonth, DateTime? now}) {
  final today = now ?? DateTime.now();
  DateTime on(int y, int m) {
    final last = DateTime(y, m + 1, 0).day;
    return DateTime(y, m, day > last ? last : day);
  }

  final thisMonth = on(today.year, today.month);
  final next = paidThisMonth || thisMonth.isBefore(DateTime(today.year, today.month, today.day))
      ? on(today.year, today.month + 1)
      : thisMonth;
  final label = DateFormat('d MMM').format(next);
  return paidThisMonth ? 'paid · next instalment $label' : 'next instalment $label';
}
