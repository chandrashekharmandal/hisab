import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/util/dates.dart';
import '../../data/providers.dart';
import '../../data/report.dart';
import '../activity/entry_sheet.dart';
import '../plan/plan_view.dart';
import '../widgets.dart';

/// Month by month: what came in, what went out, where it went, how it was
/// paid, day by day, and the biggest payments.
class MonthlyReportScreen extends ConsumerStatefulWidget {
  const MonthlyReportScreen({super.key, this.month});

  final YearMonth? month;

  @override
  ConsumerState<MonthlyReportScreen> createState() => _MonthlyReportScreenState();
}

class _MonthlyReportScreenState extends ConsumerState<MonthlyReportScreen> {
  late YearMonth _month = widget.month ?? YearMonth.now();

  /// The 12 months shown in the trend end here (this month, or later if
  /// you step past it).
  late YearMonth _end = _month.compareTo(YearMonth.now()) > 0 ? _month : YearMonth.now();

  void _go(YearMonth m) {
    setState(() {
      _month = m;
      if (m.compareTo(_end) > 0) _end = m;
      var first = _end;
      for (var i = 1; i < 12; i++) {
        first = first.previous;
      }
      if (m.compareTo(first) < 0) _end = _addMonths(m, 11);
    });
  }

  static YearMonth _addMonths(YearMonth m, int n) {
    var x = m;
    for (var i = 0; i < n; i++) {
      x = x.next;
    }
    return x;
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final entries = ref.watch(yearEntriesProvider(_end)).value;
    final months = entries == null ? null : summarizeMonths(entries, _end, 12);
    final idx = months?.indexWhere((s) => s.month == _month) ?? -1;
    final s = idx < 0 ? null : months![idx];
    final prev = idx > 0 ? months![idx - 1] : null;
    final isCurrent = _month == YearMonth.now();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Monthly report'),
        actions: [
          IconButton(
            tooltip: 'Previous month',
            onPressed: () => _go(_month.previous),
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Center(child: Text(DateFormat('MMM yy').format(_month.firstDay), style: t.titleSmall)),
          IconButton(
            tooltip: 'Next month',
            onPressed: isCurrent ? null : () => _go(_month.next),
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
      body: months == null || s == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
              children: [
                _MonthTrend(months: months, selected: _month, onPick: _go),
                Gaps.h12,
                _Headline(s: s, prev: prev),
                Gaps.h12,
                _Sectors(s: s, prev: prev),
                Gaps.h12,
                _PaidWith(s: s),
                Gaps.h12,
                _Daily(s: s),
                if (s.biggest.isNotEmpty) ...[
                  const SectionTitle('Biggest payments'),
                  Panel(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    child: Column(
                      children: [
                        for (final e in s.biggest)
                          EntryTile(e, showDate: true, onTap: () => showEntrySheet(context, e)),
                      ],
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

// ------------------------------------------------------------------ trend

/// Spent per month over the last 12 months; tap a month to open it.
class _MonthTrend extends ConsumerWidget {
  const _MonthTrend({required this.months, required this.selected, required this.onPick});

  final List<MonthSummary> months;
  final YearMonth selected;
  final ValueChanged<YearMonth> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final cs = Theme.of(context).colorScheme;
    final hidden = ref.watch(hideAmountsProvider);
    final maxV = months.fold(0, (a, m) => m.spent > a ? m.spent : a);
    final active = months.where((m) => m.spent > 0).toList();
    final avg = active.isEmpty ? 0 : active.fold(0, (a, m) => a + m.spent) ~/ active.length;
    return Panel(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Spent each month', style: t.titleSmall)),
              if (avg > 0)
                Text(
                  'avg ${hidden ? '•••' : compactRupees(avg)}',
                  style: t.labelMedium?.copyWith(color: c.muted),
                ),
            ],
          ),
          Gaps.h12,
          SizedBox(
            height: 140,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final m in months)
                  Expanded(
                    child: Semantics(
                      button: true,
                      label: '${m.month.label}: spent ${rupees(m.spent, paiseDigits: false)}',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => onPick(m.month),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              if (m.month == selected && !hidden && m.spent > 0)
                                FittedBox(
                                  child: Text(
                                    compactRupees(m.spent),
                                    style: t.labelSmall?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                ),
                              Gaps.h4,
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 250),
                                height: maxV == 0
                                    ? 2
                                    : (90 * m.spent / maxV).clamp(2, 90).toDouble(),
                                decoration: BoxDecoration(
                                  color: m.month == selected
                                      ? cs.primary
                                      : cs.primary.withValues(alpha: 0.3),
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(4),
                                  ),
                                ),
                              ),
                              Gaps.h4,
                              FittedBox(
                                child: Text(
                                  m.month.shortLabel,
                                  style: t.labelSmall?.copyWith(
                                    color: m.month == selected ? cs.primary : c.muted,
                                    fontWeight: m.month == selected ? FontWeight.w700 : null,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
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

// ------------------------------------------------------------------ headline

class _Headline extends StatelessWidget {
  const _Headline({required this.s, required this.prev});

  final MonthSummary s;
  final MonthSummary? prev;

  @override
  Widget build(BuildContext context) {
    final c = HisabColors.of(context);
    final t = Theme.of(context).textTheme;
    final change = prev == null ? null : percentChange(prev!.spent, s.spent);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.month.label, style: t.titleMedium),
          Gaps.h12,
          Row(
            children: [
              Expanded(
                child: _Tile(
                  icon: Icons.south_west_rounded,
                  label: 'Money in',
                  paise: s.moneyIn,
                  color: c.income,
                ),
              ),
              Gaps.w8,
              Expanded(
                child: _Tile(
                  icon: Icons.north_east_rounded,
                  label: 'Spent',
                  paise: s.spent,
                  color: c.expense,
                  note: change == null
                      ? null
                      : '${change >= 0 ? '▲' : '▼'} ${change.abs()}% vs ${prev!.month.shortLabel}',
                ),
              ),
            ],
          ),
          Gaps.h8,
          Row(
            children: [
              Expanded(
                child: _Tile(
                  icon: Icons.trending_up_rounded,
                  label: 'Invested',
                  paise: s.invested,
                  color: c.funds,
                ),
              ),
              Gaps.w8,
              Expanded(
                child: _Tile(
                  icon: s.leftOver >= 0 ? Icons.savings_rounded : Icons.warning_amber_rounded,
                  label: s.leftOver >= 0 ? 'Left over' : 'Spent more than came in',
                  paise: s.leftOver.abs(),
                  color: s.leftOver >= 0 ? c.income : c.expense,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.label,
    required this.paise,
    required this.color,
    this.note,
  });

  final IconData icon;
  final String label;
  final int paise;
  final Color color;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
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
              Flexible(
                child: Text(label, style: t.labelMedium, overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
          Gaps.h8,
          MoneyText(paise, paiseDigits: false, style: t.titleLarge),
          if (note != null) Text(note!, style: t.labelSmall?.copyWith(color: c.muted)),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ sectors

class _Sectors extends StatelessWidget {
  const _Sectors({required this.s, required this.prev});

  final MonthSummary s;
  final MonthSummary? prev;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final rows = s.sectors;
    final total = s.spent;
    return Panel(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Where it went', style: t.titleSmall),
          Gaps.h8,
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'Nothing spent this month.',
                style: t.bodyMedium?.copyWith(color: c.muted),
              ),
            ),
          for (final e in rows)
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SectorEntriesScreen(month: s.month, category: e.key),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                child: Row(
                  children: [
                    IconBubble(categoryIcon(e.key), color: categoryColor(e.key), size: 34),
                    Gaps.w12,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(child: Text(e.key.label, style: t.bodyMedium)),
                              MoneyText(e.value, paiseDigits: false, style: t.titleSmall),
                            ],
                          ),
                          Gaps.h4,
                          Meter(
                            fraction: total == 0 ? 0 : e.value / total,
                            color: categoryColor(e.key),
                            height: 5,
                          ),
                          Gaps.h4,
                          Text(
                            [
                              '${total == 0 ? 0 : (e.value * 100 / total).round()}% of spending',
                              if (prev != null)
                                switch (percentChange(prev!.breakdown.of(e.key), e.value)) {
                                  null => 'new vs ${prev!.month.shortLabel}',
                                  final p =>
                                    '${p >= 0 ? '▲' : '▼'} ${p.abs()}% vs '
                                        '${prev!.month.shortLabel}',
                                },
                            ].join(' · '),
                            style: t.labelSmall?.copyWith(color: c.muted),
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
    );
  }
}

// ------------------------------------------------------------------ paid with

class _PaidWith extends StatelessWidget {
  const _PaidWith({required this.s});

  final MonthSummary s;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final other = (s.spent - s.fromBanks - s.fromCards).clamp(0, s.spent);
    final parts = [
      (Icons.account_balance_rounded, 'Bank accounts', s.fromBanks, c.cash),
      (Icons.credit_card_rounded, 'Credit cards', s.fromCards, c.stocks),
      if (other > 0) (Icons.more_horiz_rounded, 'Cash & other', other, c.muted),
    ];
    final total = parts.fold(0, (a, p) => a + p.$3);
    return Panel(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Paid with', style: t.titleSmall),
          Gaps.h12,
          if (total > 0)
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: SizedBox(
                height: 10,
                child: Row(
                  children: [
                    for (final (i, p) in parts.where((p) => p.$3 > 0).indexed) ...[
                      if (i > 0)
                        SizedBox(width: 2, child: ColoredBox(color: Theme.of(context).cardColor)),
                      Expanded(
                        flex: (p.$3 * 1000 ~/ total).clamp(1, 1000),
                        child: ColoredBox(color: p.$4),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          Gaps.h8,
          for (final p in parts)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(color: p.$4, borderRadius: BorderRadius.circular(3)),
                  ),
                  Gaps.w8,
                  Icon(p.$1, size: 16, color: c.muted),
                  Gaps.w8,
                  Expanded(child: Text(p.$2, style: t.bodyMedium)),
                  MoneyText(p.$3, paiseDigits: false, style: t.bodyMedium),
                  SizedBox(
                    width: 48,
                    child: Text(
                      total == 0 ? '' : '${(p.$3 * 100 / total).round()}%',
                      textAlign: TextAlign.end,
                      style: t.labelMedium?.copyWith(color: c.muted),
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

// ------------------------------------------------------------------ daily

class _Daily extends ConsumerStatefulWidget {
  const _Daily({required this.s});

  final MonthSummary s;

  @override
  ConsumerState<_Daily> createState() => _DailyState();
}

class _DailyState extends ConsumerState<_Daily> {
  int? _day;

  @override
  void didUpdateWidget(_Daily old) {
    super.didUpdateWidget(old);
    if (old.s.month != widget.s.month) _day = null;
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final cs = Theme.of(context).colorScheme;
    final daily = widget.s.daily;
    final maxV = daily.fold(0, (a, v) => v > a ? v : a);
    final days = daily.where((v) => v > 0).length;
    final day = _day;
    final m = widget.s.month;
    return Panel(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Day by day', style: t.titleSmall)),
              if (day != null)
                Row(
                  children: [
                    Text(
                      '${DateFormat('d MMM').format(DateTime(m.year, m.month, day + 1))}: ',
                      style: t.labelMedium?.copyWith(color: c.muted),
                    ),
                    MoneyText(daily[day], paiseDigits: false, style: t.labelLarge),
                  ],
                )
              else
                Text(
                  days == 0 ? 'No spending' : 'Spent on $days day${days == 1 ? '' : 's'}',
                  style: t.labelMedium?.copyWith(color: c.muted),
                ),
            ],
          ),
          Gaps.h12,
          SizedBox(
            height: 80,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < daily.length; i++)
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => _day = _day == i ? null : i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 1),
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Container(
                            height: maxV == 0 || daily[i] == 0
                                ? 2
                                : (76 * daily[i] / maxV).clamp(3, 76).toDouble(),
                            decoration: BoxDecoration(
                              color: daily[i] == 0
                                  ? c.muted.withValues(alpha: 0.2)
                                  : (day == i ? cs.primary : cs.primary.withValues(alpha: 0.55)),
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(2)),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Gaps.h4,
          Row(
            children: [
              Text('1', style: t.labelSmall?.copyWith(color: c.muted)),
              const Spacer(),
              Text('15', style: t.labelSmall?.copyWith(color: c.muted)),
              const Spacer(),
              Text('${daily.length}', style: t.labelSmall?.copyWith(color: c.muted)),
            ],
          ),
        ],
      ),
    );
  }
}
