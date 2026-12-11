import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/util/dates.dart';
import '../../data/categories.dart';
import '../../data/database.dart';
import '../../data/ledger.dart';
import '../../data/plan.dart';
import '../../data/providers.dart';
import '../../sms/sms_channel.dart';
import '../activity/entry_sheet.dart';
import '../chrome.dart';
import '../logo.dart';
import '../plan/plan_view.dart';
import '../report/monthly_report.dart';
import '../settings/auto_track_screen.dart';
import '../settings/duplicates_screen.dart';
import '../settings/review_screen.dart';
import '../settings/settings_screen.dart';
import '../shell.dart';
import '../widgets.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final totals = ref.watch(totalsProvider);
    final hidden = ref.watch(hideAmountsProvider);
    final review = ref.watch(reviewProvider).value ?? const [];

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            final s = await ref.read(smsSyncProvider).run();
            await ref.read(ledgerProvider).runAutoSip();
            if (context.mounted && SmsChannel.isSupported) showSnack(context, s.toString());
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
            children: [
              ScreenHeader(
                accent: tabAccents[0],
                leading: const HisabLogo(size: 46),
                eyebrow: _greeting(),
                title: 'Your money',
                subtitle: DateFormat('EEEE, d MMMM').format(DateTime.now()),
                actions: [
                  HeaderAction(
                    tooltip: hidden ? 'Show amounts' : 'Hide amounts',
                    onPressed: () =>
                        ref.read(ledgerProvider).setPref('hideAmounts', hidden ? 'off' : 'on'),
                    icon: hidden ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                  ),
                  HeaderAction(
                    tooltip: 'Settings',
                    onPressed: () =>
                        Navigator.of(context)
                            .push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen())),
                    icon: Icons.tune_rounded,
                  ),
                ],
              ),
              Gaps.h16,
              if (totals == null)
                const SizedBox(height: 220, child: Center(child: CircularProgressIndicator()))
              else ...[
                _HeroCard(totals: totals),
                Gaps.h12,
                if (review.isNotEmpty) ...[_ReviewBanner(count: review.length), Gaps.h12],
                const _DuplicatesBanner(),
                const _AutoTrackCard(),
                const _JustTracked(),
                _AllocationCard(totals: totals),
                Gaps.h12,
                const _ThisMonthCard(),
                Gaps.h12,
                const _PlanCard(),
                Gaps.h12,
                _CardsSummary(totals: totals),
                if (totals.loanOutstanding > 0) ...[Gaps.h12, _LoansSummary(totals: totals)],
                const _SplitSummary(),
                Gaps.h8,
                const _Recent(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static String _greeting() {
    final h = DateTime.now().hour;
    final part = h < 12
        ? 'Good morning'
        : h < 17
        ? 'Good afternoon'
        : 'Good evening';
    return part;
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.totals});

  final Totals totals;

  @override
  Widget build(BuildContext context) {
    final c = HisabColors.of(context);
    const white = Colors.white;
    final soft = white.withValues(alpha: 0.78);
    return Container(
      decoration: BoxDecoration(
        gradient: c.hero,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: c.heroStart.withValues(alpha: 0.35),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Soft decorative circles.
          Positioned(right: -40, top: -50, child: _Blob(size: 180, alpha: 0.10)),
          Positioned(right: 60, bottom: -70, child: _Blob(size: 140, alpha: 0.07)),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.account_balance_wallet_rounded, color: soft, size: 18),
                    Gaps.w8,
                    Text(
                      'Total · investments + cash',
                      style: TextStyle(color: soft, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
                Gaps.h12,
                HeroAmount(totals.total, color: white),
                Gaps.h20,
                Row(
                  children: [
                    Expanded(
                      child: _HeroTile(
                        icon: Icons.trending_up_rounded,
                        label: 'Stocks & MF',
                        paise: totals.investments,
                        sub: 'MF ${_c(totals.mutualFunds)} · Stocks ${_c(totals.stocks)}',
                        onTap: () => _goWealth(context),
                      ),
                    ),
                    Gaps.w12,
                    Expanded(
                      child: _HeroTile(
                        icon: Icons.account_balance_rounded,
                        label: 'Cash in banks',
                        paise: totals.cash,
                        sub: 'All bank balances',
                        onTap: () => _goVault(context),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _c(int p) => compactRupees(p);

  static void _goWealth(BuildContext context) =>
      ProviderScope.containerOf(context).read(tabProvider.notifier).go(2);

  static void _goVault(BuildContext context) =>
      ProviderScope.containerOf(context).read(tabProvider.notifier).go(5);
}

class _Blob extends StatelessWidget {
  const _Blob({required this.size, required this.alpha});

  final double size;
  final double alpha;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: Colors.white.withValues(alpha: alpha),
    ),
  );
}

class _HeroTile extends ConsumerWidget {
  const _HeroTile({
    required this.icon,
    required this.label,
    required this.paise,
    required this.sub,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final int paise;
  final String sub;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hidden = ref.watch(hideAmountsProvider);
    return Material(
      color: Colors.white.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: Colors.white, size: 16),
                  Gaps.w4,
                  Expanded(
                    child: Text(
                      label,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              Gaps.h8,
              MoneyText(
                paise,
                paiseDigits: false,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Gaps.h4,
              Text(
                hidden ? ' ' : sub,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 11.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DuplicatesBanner extends ConsumerWidget {
  const _DuplicatesBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = ref.watch(duplicatesProvider).value?.length ?? 0;
    if (n == 0) return const SizedBox.shrink();
    final c = HisabColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Panel(
        color: c.expense.withValues(alpha: 0.1),
        onTap: () =>
            Navigator.of(context)
                .push(MaterialPageRoute<void>(builder: (_) => const DuplicatesScreen())),
        child: Row(
          children: [
            IconBubble(Icons.content_copy_rounded, color: c.expense),
            Gaps.w12,
            Expanded(
              child: Text(
                '$n possible duplicate payment${n == 1 ? '' : 's'} · review',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            const Icon(Icons.chevron_right_rounded),
          ],
        ),
      ),
    );
  }
}

class _ReviewBanner extends StatelessWidget {
  const _ReviewBanner({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final c = HisabColors.of(context);
    return Panel(
      color: c.warn.withValues(alpha: 0.12),
      onTap: () =>
          Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ReviewScreen())),
      child: Row(
        children: [
          IconBubble(Icons.mark_email_unread_rounded, color: c.warn),
          Gaps.w12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$count captured SMS ${count == 1 ? 'needs' : 'need'} an account',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Text(
                  'Pick the bank or card so balances stay right',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.muted),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded),
        ],
      ),
    );
  }
}

/// Invites you to finish auto-tracking setup (Android only).
class _AutoTrackCard extends ConsumerWidget {
  const _AutoTrackCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!SmsChannel.isSupported) return const SizedBox.shrink();
    final sms = ref.watch(smsAccessProvider).value;
    final notif = ref.watch(notificationAccessProvider).value;
    final dismissed = ref.watch(prefProvider('autoTrackHint2')).value == 'off';
    if (sms == null || notif == null || (sms && notif) || dismissed) {
      return const SizedBox.shrink();
    }
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Panel(
        color: cs.primaryContainer.withValues(alpha: 0.6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconBubble(Icons.bolt_rounded, color: cs.primary),
            Gaps.w12,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Track every payment automatically', style: t.titleSmall),
                  Text(
                    [
                      sms ? '✓ Bank SMS' : '○ Bank SMS',
                      notif ? '✓ Payment app notifications' : '○ Payment app notifications',
                    ].join('   '),
                    style: t.bodySmall,
                  ),
                  Gaps.h8,
                  Row(
                    children: [
                      FilledButton(
                        style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                        onPressed: () => Navigator.of(context)
                            .push(MaterialPageRoute<void>(builder: (_) => const AutoTrackScreen())),
                        child: const Text('Set up'),
                      ),
                      TextButton(
                        onPressed: () => ref.read(ledgerProvider).setPref('autoTrackHint2', 'off'),
                        child: const Text('Later'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Payments recorded from SMS / notifications since you last looked, with a
/// one-tap category fix.
class _JustTracked extends ConsumerWidget {
  const _JustTracked();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lastSeen = int.tryParse(ref.watch(prefProvider('lastSeenAuto')).value ?? '') ?? 0;
    final items = ref.watch(autoSinceProvider(lastSeen)).value ?? const <Entry>[];
    if (items.isEmpty) return const SizedBox.shrink();
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final cs = Theme.of(context).colorScheme;
    final maxId = items.map((e) => e.id).reduce((a, b) => a > b ? a : b);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Panel(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.bolt_rounded, color: cs.primary, size: 20),
                Gaps.w8,
                Expanded(
                  child: Text(
                    '${items.length} payment${items.length == 1 ? '' : 's'} tracked for you',
                    style: t.titleSmall,
                  ),
                ),
                TextButton(
                  onPressed: () => ref.read(ledgerProvider).setPref('lastSeenAuto', '$maxId'),
                  child: const Text('All good'),
                ),
              ],
            ),
            Text('Tap a category to fix it.', style: t.bodySmall?.copyWith(color: c.muted)),
            for (final e in items.take(5)) _TrackedRow(e),
            if (items.length > 5)
              TextButton(
                onPressed: () => ref.read(tabProvider.notifier).go(1),
                child: Text('See ${items.length - 5} more in Activity'),
              ),
          ],
        ),
      ),
    );
  }
}

class _TrackedRow extends ConsumerWidget {
  const _TrackedRow(this.e);

  final Entry e;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final cat = Category.fromId(e.category);
    final sign = entrySign(e);
    final kind = EntryKind.fromId(e.kind);
    final canRecategorise = kind == EntryKind.spend || kind == EntryKind.income;
    return InkWell(
      onTap: () => showEntrySheet(context, e),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entryTitle(e),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.bodyMedium,
                  ),
                  Gaps.h4,
                  ActionChip(
                    visualDensity: VisualDensity.compact,
                    avatar: Icon(categoryIcon(cat), size: 16, color: categoryColor(cat)),
                    label: Text(cat.label),
                    onPressed: canRecategorise
                        ? () => _pickCategory(context, ref, kind == EntryKind.income)
                        : null,
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                MoneyText(
                  sign == 0 ? e.amount : e.amount * sign,
                  plus: sign > 0,
                  style: t.titleSmall,
                  color: sign > 0 ? c.income : null,
                ),
                Text(HolderNames(ref).subtitle(e), style: t.labelSmall?.copyWith(color: c.muted)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickCategory(BuildContext context, WidgetRef ref, bool income) async {
    final cats = income ? Category.incomeCategories : Category.spendCategories;
    final picked = await showModalBottomSheet<Category>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final cat in cats)
                ChoiceChip(
                  avatar: Icon(categoryIcon(cat), size: 18, color: categoryColor(cat)),
                  label: Text(cat.label),
                  selected: cat.id == e.category,
                  onSelected: (_) => Navigator.pop(ctx, cat),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked != null) await ref.read(ledgerProvider).setCategory(e, picked);
  }
}

class _AllocationCard extends StatelessWidget {
  const _AllocationCard({required this.totals});

  final Totals totals;

  @override
  Widget build(BuildContext context) {
    final c = HisabColors.of(context);
    final t = Theme.of(context).textTheme;
    final parts = [
      (label: 'Cash in banks', value: totals.cash, color: c.cash),
      (label: 'Mutual funds', value: totals.mutualFunds, color: c.funds),
      (label: 'Stocks', value: totals.stocks, color: c.stocks),
    ];
    final total = totals.total;
    final surface = Theme.of(context).colorScheme.surfaceContainerLow;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Where your money is', style: t.titleMedium),
          Gaps.h16,
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 14,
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
          Gaps.h16,
          for (final p in parts)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: p.color,
                      borderRadius: BorderRadius.circular(3),
                      border: Border.all(color: surface, width: 1),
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
                    child: MoneyText(
                      p.value,
                      paiseDigits: false,
                      textAlign: TextAlign.right,
                      style: t.titleSmall,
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

class _ThisMonthCard extends ConsumerWidget {
  const _ThisMonthCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = YearMonth.now();
    final entries = ref.watch(monthEntriesProvider(month)).value ?? const [];
    final c = HisabColors.of(context);
    final t = Theme.of(context).textTheme;
    var spent = 0;
    var added = 0;
    var auto = 0;
    final byCat = <Category, int>{};
    for (final e in entries) {
      final kind = EntryKind.fromId(e.kind);
      if (kind == EntryKind.spend) {
        spent += e.amount;
        final cat = Category.fromId(e.category);
        byCat[cat] = (byCat[cat] ?? 0) + e.amount;
        if (e.source == 'sms') auto++;
      } else if (kind == EntryKind.income) {
        added += e.amount;
      }
    }
    final top = byCat.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return Panel(
      onTap: () =>
          Navigator.of(context)
              .push(MaterialPageRoute<void>(builder: (_) => const MonthlyReportScreen())),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(month.label, style: t.titleMedium)),
              Icon(Icons.bar_chart_rounded, size: 20, color: c.muted),
              Gaps.w8,
              if (auto > 0)
                Chip(
                  visualDensity: VisualDensity.compact,
                  avatar: const Icon(Icons.bolt_rounded, size: 16),
                  label: Text('$auto auto-tracked'),
                ),
            ],
          ),
          Gaps.h12,
          Row(
            children: [
              Expanded(
                child: _Stat(
                  icon: Icons.north_east_rounded,
                  color: c.expense,
                  label: 'Spent',
                  paise: spent,
                ),
              ),
              Gaps.w12,
              Expanded(
                child: _Stat(
                  icon: Icons.south_west_rounded,
                  color: c.income,
                  label: 'Money added',
                  paise: added,
                ),
              ),
            ],
          ),
          if (top.isNotEmpty) ...[
            Gaps.h16,
            for (final e in top.take(3))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    IconBubble(categoryIcon(e.key), color: categoryColor(e.key), size: 32),
                    Gaps.w12,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(child: Text(e.key.label, style: t.bodyMedium)),
                              MoneyText(e.value, paiseDigits: false, style: t.bodyMedium),
                            ],
                          ),
                          Gaps.h4,
                          Meter(
                            fraction: spent == 0 ? 0 : e.value / spent,
                            color: categoryColor(e.key),
                            height: 5,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// This month's plan at a glance, or a nudge to make one.
class _PlanCard extends ConsumerWidget {
  const _PlanCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = YearMonth.now();
    final plan = ref.watch(planProvider(month)).value;
    final entries = ref.watch(monthEntriesProvider(month)).value ?? const <Entry>[];
    final c = HisabColors.of(context);
    final t = Theme.of(context).textTheme;
    void open() =>
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PlanScreen()));
    if (plan == null) {
      return Panel(
        onTap: open,
        child: Row(
          children: [
            IconBubble(Icons.event_note_rounded, color: Theme.of(context).colorScheme.primary),
            Gaps.w12,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Make my plan', style: t.titleSmall),
                  Text(
                    'Decide what to spend on each sector in ${month.shortLabel}',
                    style: t.bodySmall?.copyWith(color: c.muted),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded),
          ],
        ),
      );
    }
    final b = SpendBreakdown.of(entries);
    final spent = b.total;
    final planned = plan.planned;
    final left = planned - spent;
    final over = [
      for (final e in plan.limits.entries)
        if (b.of(e.key) > e.value) e.key.label,
    ];
    final fraction = planned == 0 ? 0.0 : spent / planned;
    return Panel(
      onTap: open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('My plan · ${month.shortLabel}', style: t.titleMedium)),
              MoneyText(
                left.abs(),
                paiseDigits: false,
                style: t.titleMedium,
                color: left >= 0 ? c.income : c.expense,
              ),
              Text(left >= 0 ? ' left' : ' over', style: t.bodyMedium?.copyWith(color: c.muted)),
            ],
          ),
          Gaps.h8,
          Meter(
            fraction: fraction,
            height: 7,
            color: fraction > 1
                ? c.expense
                : fraction >= 0.85
                ? c.warn
                : Theme.of(context).colorScheme.primary,
          ),
          Gaps.h8,
          Text(
            '${rupees(spent, paiseDigits: false)} of ${rupees(planned, paiseDigits: false)} spent',
            style: t.bodySmall?.copyWith(color: c.muted),
          ),
          if (over.isNotEmpty)
            Text('Over plan: ${over.join(', ')}', style: t.bodySmall?.copyWith(color: c.expense)),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.color, required this.label, required this.paise});

  final IconData icon;
  final Color color;
  final String label;
  final int paise;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              Gaps.w4,
              Text(label, style: t.labelLarge?.copyWith(color: color)),
            ],
          ),
          Gaps.h8,
          MoneyText(paise, paiseDigits: false, style: t.titleLarge),
        ],
      ),
    );
  }
}

class _CardsSummary extends ConsumerWidget {
  const _CardsSummary({required this.totals});

  final Totals totals;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (totals.cardLimit == 0) return const SizedBox.shrink();
    final c = HisabColors.of(context);
    final t = Theme.of(context).textTheme;
    final used = totals.cardDues / totals.cardLimit;
    final color = used > 0.6 ? c.expense : (used > 0.3 ? c.warn : c.income);
    return Panel(
      onTap: () => ProviderScope.containerOf(context).read(tabProvider.notifier).go(5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBubble(Icons.credit_card_rounded, color: Theme.of(context).colorScheme.primary),
              Gaps.w12,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Credit card dues', style: t.titleSmall),
                    Text(
                      'Not subtracted from your total',
                      style: t.bodySmall?.copyWith(color: c.muted),
                    ),
                  ],
                ),
              ),
              MoneyText(totals.cardDues, paiseDigits: false, style: t.titleMedium),
            ],
          ),
          Gaps.h12,
          Meter(fraction: used, color: color),
          Gaps.h8,
          Row(
            children: [
              Text('${(used * 100).toStringAsFixed(0)}% of limit used', style: t.bodySmall),
              const Spacer(),
              Text('Available ', style: t.bodySmall?.copyWith(color: c.muted)),
              MoneyText(totals.cardAvailable, compact: true, style: t.bodySmall),
            ],
          ),
        ],
      ),
    );
  }
}

class _LoansSummary extends StatelessWidget {
  const _LoansSummary({required this.totals});

  final Totals totals;

  @override
  Widget build(BuildContext context) {
    final c = HisabColors.of(context);
    final t = Theme.of(context).textTheme;
    return Panel(
      onTap: () => ProviderScope.containerOf(context).read(tabProvider.notifier).go(4),
      child: Row(
        children: [
          const IconBubble(Icons.request_quote_rounded, color: Color(0xFF8E5BD8)),
          Gaps.w12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Loans outstanding', style: t.titleSmall),
                Row(
                  children: [
                    Text('EMIs ', style: t.bodySmall?.copyWith(color: c.muted)),
                    MoneyText(totals.monthlyEmi, paiseDigits: false, style: t.bodySmall),
                    Text(' /mo · not subtracted', style: t.bodySmall?.copyWith(color: c.muted)),
                  ],
                ),
              ],
            ),
          ),
          MoneyText(totals.loanOutstanding, paiseDigits: false, style: t.titleMedium),
        ],
      ),
    );
  }
}

class _SplitSummary extends ConsumerWidget {
  const _SplitSummary();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(splitProvider).value;
    if (d == null || (d.owedToMe == 0 && d.iOwe == 0)) return const SizedBox.shrink();
    final c = HisabColors.of(context);
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Panel(
        onTap: () => ref.read(tabProvider.notifier).go(3),
        child: Row(
          children: [
            const IconBubble(Icons.call_split_rounded, color: Color(0xFF0E8A6A)),
            Gaps.w12,
            Expanded(child: Text('Split with friends', style: t.titleSmall)),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (d.owedToMe > 0)
                  Row(
                    children: [
                      Text('get back ', style: t.labelSmall?.copyWith(color: c.muted)),
                      MoneyText(
                        d.owedToMe,
                        paiseDigits: false,
                        style: t.titleSmall?.copyWith(color: c.income),
                      ),
                    ],
                  ),
                if (d.iOwe > 0)
                  Row(
                    children: [
                      Text('you owe ', style: t.labelSmall?.copyWith(color: c.muted)),
                      MoneyText(
                        d.iOwe,
                        paiseDigits: false,
                        style: t.titleSmall?.copyWith(color: c.warn),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Recent extends ConsumerWidget {
  const _Recent();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(recentEntriesProvider).value ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          'Recent activity',
          action: entries.isEmpty ? null : 'See all',
          onAction: () => ref.read(tabProvider.notifier).go(1),
        ),
        if (entries.isEmpty)
          const Panel(
            child: EmptyHint(
              icon: Icons.receipt_long_rounded,
              title: 'Nothing recorded yet',
              message: 'Spends from bank SMS appear here automatically, or tap Add.',
            ),
          )
        else
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(
              children: [
                for (final e in entries)
                  EntryTile(e, showDate: true, onTap: () => showEntrySheet(context, e)),
              ],
            ),
          ),
      ],
    );
  }
}
