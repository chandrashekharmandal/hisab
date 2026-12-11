import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/util/dates.dart';
import '../../data/categories.dart';
import '../../data/database.dart';
import '../../data/plan.dart';
import '../../data/providers.dart';
import '../activity/entry_sheet.dart';
import '../widgets.dart';

void _push(BuildContext context, Widget screen) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

/// Spent against planned, coloured by how close it is.
Color _meterColor(HisabColors c, Category cat, int spent, int planned) {
  if (planned <= 0) return categoryColor(cat);
  if (spent > planned) return c.expense;
  if (spent >= planned * 0.85) return c.warn;
  return categoryColor(cat);
}

/// The month's plan against what was actually spent, sector by sector.
/// Shown in Activity → Plan and on its own from Home.
class PlanView extends ConsumerWidget {
  const PlanView({super.key, required this.month});

  final YearMonth month;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final planAsync = ref.watch(planProvider(month));
    final entries = ref.watch(monthEntriesProvider(month)).value;
    if (entries == null || !planAsync.hasValue) {
      return const SizedBox(height: 200, child: Center(child: CircularProgressIndicator()));
    }
    final plan = planAsync.value;
    final b = SpendBreakdown.of(entries);
    final c = HisabColors.of(context);
    final t = Theme.of(context).textTheme;

    final sectors = {...?plan?.limits.keys, ...b.spent.keys}.toList()
      ..sort((x, y) {
        final px = plan?.limits[x] ?? 0;
        final py = plan?.limits[y] ?? 0;
        if ((px > 0) != (py > 0)) return px > 0 ? -1 : 1;
        final byPlan = py.compareTo(px);
        return byPlan != 0 ? byPlan : b.of(y).compareTo(b.of(x));
      });
    final unsorted = b.unsorted.where((e) => e.kind == 'spend').toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (plan == null)
          _NoPlan(month: month)
        else
          _Summary(month: month, plan: plan, breakdown: b),
        if (unsorted.isNotEmpty) ...[
          Gaps.h12,
          Panel(
            color: c.warn.withValues(alpha: 0.12),
            onTap: () => _push(context, SortSpendsScreen(month: month)),
            child: Row(
              children: [
                Icon(Icons.category_rounded, color: c.warn),
                Gaps.w12,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${unsorted.length} payment${unsorted.length == 1 ? '' : 's'} without a sector',
                        style: t.titleSmall,
                      ),
                      Text(
                        '${rupees(unsorted.fold(0, (a, e) => a + e.amount), paiseDigits: false)} '
                        'in “Other”. Tap to sort them.',
                        style: t.bodySmall?.copyWith(color: c.muted),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded),
              ],
            ),
          ),
        ],
        Gaps.h8,
        SectionTitle(
          'Where your money went',
          action: plan == null ? null : 'Edit plan',
          onAction: plan == null ? null : () => _push(context, PlanEditScreen(month: month)),
        ),
        if (sectors.isEmpty)
          const Panel(
            child: EmptyHint(
              icon: Icons.pie_chart_rounded,
              title: 'Nothing spent yet',
              message: 'Spends, EMIs and investments for this month show up here by sector.',
            ),
          )
        else
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(
              children: [
                for (final cat in sectors)
                  _SectorRow(
                    cat: cat,
                    spent: b.of(cat),
                    planned: plan?.limits[cat],
                    share: b.total == 0 ? 0 : b.of(cat) / b.total,
                    onTap: () => _push(context, SectorEntriesScreen(month: month, category: cat)),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _NoPlan extends StatelessWidget {
  const _NoPlan({required this.month});

  final YearMonth month;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBubble(Icons.event_note_rounded, color: Theme.of(context).colorScheme.primary),
              Gaps.w12,
              Expanded(child: Text('Plan ${month.label}', style: t.titleMedium)),
            ],
          ),
          Gaps.h12,
          Text(
            'Decide how much to spend on each sector this month. As payments come in '
            '(typed or from SMS) you see what is left in each one.',
            style: t.bodyMedium?.copyWith(color: c.muted),
          ),
          Gaps.h16,
          FilledButton.icon(
            onPressed: () => _push(context, PlanEditScreen(month: month)),
            icon: const Icon(Icons.edit_note_rounded),
            label: const Text('Make my plan'),
          ),
        ],
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.month, required this.plan, required this.breakdown});

  final YearMonth month;
  final MonthPlan plan;
  final SpendBreakdown breakdown;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final spent = breakdown.total;
    final planned = plan.planned;
    final left = planned - spent;
    final now = DateTime.now();
    final isCurrent = month == YearMonth.of(now);
    final daysLeft = isCurrent ? month.lastDay.day - now.day + 1 : 0;
    final fraction = planned == 0 ? 0.0 : spent / planned;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Plan for ${month.label}', style: t.titleMedium)),
              IconButton(
                tooltip: 'Edit plan',
                visualDensity: VisualDensity.compact,
                onPressed: () => _push(context, PlanEditScreen(month: month)),
                icon: const Icon(Icons.edit_rounded, size: 20),
              ),
            ],
          ),
          Gaps.h8,
          Row(
            children: [
              Expanded(
                child: _Figure(label: 'Planned', paise: planned),
              ),
              Expanded(
                child: _Figure(label: 'Spent', paise: spent, color: c.expense),
              ),
              Expanded(
                child: _Figure(
                  label: left >= 0 ? 'Left' : 'Over',
                  paise: left.abs(),
                  color: left >= 0 ? c.income : c.expense,
                ),
              ),
            ],
          ),
          Gaps.h12,
          Meter(
            fraction: fraction,
            height: 8,
            color: fraction > 1
                ? c.expense
                : fraction >= 0.85
                ? c.warn
                : Theme.of(context).colorScheme.primary,
          ),
          Gaps.h8,
          Text(
            [
              '${(fraction * 100).round()}% of the plan used',
              if (isCurrent && left > 0 && daysLeft > 0)
                '${rupees(left ~/ daysLeft, paiseDigits: false)} a day for $daysLeft '
                    'day${daysLeft == 1 ? '' : 's'}',
            ].join(' · '),
            style: t.bodySmall?.copyWith(color: c.muted),
          ),
          if (plan.income > 0) ...[
            const Divider(height: 24),
            Row(
              children: [
                Expanded(
                  child: _Figure(label: 'Money for the month', paise: plan.income),
                ),
                Expanded(
                  child: _Figure(
                    label: plan.unplanned >= 0 ? 'Planned to save' : 'Planned over income',
                    paise: plan.unplanned.abs(),
                    color: plan.unplanned >= 0 ? c.income : c.expense,
                  ),
                ),
              ],
            ),
            Gaps.h8,
            Text(
              'Money added so far: ${rupees(breakdown.income, paiseDigits: false)}',
              style: t.bodySmall?.copyWith(color: c.muted),
            ),
          ],
        ],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.paise, this.color});

  final String label;
  final int paise;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: t.labelMedium?.copyWith(color: c.muted)),
        Gaps.h4,
        MoneyText(paise, paiseDigits: false, style: t.titleMedium, color: color),
      ],
    );
  }
}

class _SectorRow extends StatelessWidget {
  const _SectorRow({
    required this.cat,
    required this.spent,
    required this.planned,
    required this.share,
    required this.onTap,
  });

  final Category cat;
  final int spent;
  final int? planned;

  /// Of everything spent this month.
  final double share;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final p = planned ?? 0;
    final String note;
    Color? noteColor;
    if (p == 0) {
      note = 'Not in plan · ${(share * 100).round()}% of spending';
    } else if (spent > p) {
      note = '${rupees(spent - p, paiseDigits: false)} over';
      noteColor = c.expense;
    } else {
      note = '${rupees(p - spent, paiseDigits: false)} left';
      if (spent >= p * 0.85) noteColor = c.warn;
    }
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
        child: Row(
          children: [
            IconBubble(categoryIcon(cat), color: categoryColor(cat), size: 38),
            Gaps.w12,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(cat.label, style: t.bodyLarge)),
                      MoneyText(spent, paiseDigits: false, style: t.titleSmall),
                      if (p > 0)
                        Text(
                          ' / ${rupees(p, paiseDigits: false)}',
                          style: t.bodySmall?.copyWith(color: c.muted),
                        ),
                    ],
                  ),
                  Gaps.h4,
                  Meter(
                    fraction: p > 0 ? spent / p : share,
                    color: _meterColor(c, cat, spent, p),
                    height: 5,
                  ),
                  Gaps.h4,
                  Text(note, style: t.bodySmall?.copyWith(color: noteColor ?? c.muted)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ screens

/// [PlanView] on its own screen, with its own month switcher.
class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key});

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  YearMonth _month = YearMonth.now();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('My plan'),
        actions: [
          IconButton(
            onPressed: () => setState(() => _month = _month.previous),
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Center(child: Text(_month.shortLabel, style: t.titleSmall)),
          IconButton(
            onPressed: () => setState(() => _month = _month.next),
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [PlanView(month: _month)],
      ),
    );
  }
}

/// Type how much you want to spend on each sector in [month].
class PlanEditScreen extends ConsumerStatefulWidget {
  const PlanEditScreen({super.key, required this.month});

  final YearMonth month;

  @override
  ConsumerState<PlanEditScreen> createState() => _PlanEditScreenState();
}

class _PlanEditScreenState extends ConsumerState<PlanEditScreen> {
  final _income = TextEditingController();
  final _limits = {for (final c in plannableCategories) c: TextEditingController()};
  SpendBreakdown? _last;
  bool _existing = false;
  String? _startedFrom;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final store = ref.read(planStoreProvider);
    final ledger = ref.read(ledgerProvider);
    final prev = widget.month.previous;
    final prevEntries = await ledger
        .watchEntries(from: prev.firstDay, to: widget.month.firstDay)
        .first;
    final last = SpendBreakdown.of(prevEntries);
    final saved = await store.load(widget.month);
    MonthPlan? start = saved;
    String? from;
    if (start == null) {
      final earlier = await store.latestBefore(widget.month);
      if (earlier != null) {
        start = earlier.$2;
        from = 'Copied from your ${earlier.$1.label} plan. Change anything, then save.';
      } else if (last.total > 0) {
        start = last.toPlan();
        from = 'Filled in from what you spent in ${prev.label}. Change anything, then save.';
      }
    }
    if (!mounted) return;
    setState(() {
      _last = last;
      _existing = saved != null;
      _startedFrom = from;
      _fill(start ?? const MonthPlan());
      _loading = false;
    });
  }

  void _fill(MonthPlan p) {
    _income.text = amountInput(p.income);
    for (final e in _limits.entries) {
      e.value.text = amountInput(p.limits[e.key] ?? 0);
    }
  }

  MonthPlan get _plan => MonthPlan(
    income: parseAmount(_income.text) ?? 0,
    limits: {
      for (final e in _limits.entries)
        if ((parseAmount(e.value.text) ?? 0) > 0) e.key: parseAmount(e.value.text)!,
    },
  );

  @override
  void dispose() {
    _income.dispose();
    for (final c in _limits.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final plan = _plan;
    await ref.read(planStoreProvider).save(widget.month, plan);
    if (!mounted) return;
    Navigator.pop(context);
    showSnack(context, plan.isEmpty ? 'Plan removed' : 'Plan saved for ${widget.month.label}');
  }

  Future<void> _delete() async {
    final ok = await confirm(
      context,
      title: 'Remove this plan?',
      message: 'Your payments stay as they are; only the plan for ${widget.month.label} goes.',
    );
    if (!ok || !mounted) return;
    await ref.read(planStoreProvider).clear(widget.month);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final plan = _plan;
    final last = _last;
    return Scaffold(
      appBar: AppBar(
        title: Text('Plan ${widget.month.label}'),
        actions: [
          if (_existing)
            IconButton(
              tooltip: 'Remove plan',
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline_rounded),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
              children: [
                if (_startedFrom != null) ...[
                  Text(_startedFrom!, style: t.bodySmall?.copyWith(color: c.muted)),
                  Gaps.h12,
                ],
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _income,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: amountFormatters,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Money for this month (optional)',
                          helperText: 'Salary and anything else you expect to get',
                          prefixText: '₹ ',
                        ),
                      ),
                      Gaps.h16,
                      Row(
                        children: [
                          Expanded(
                            child: _Figure(label: 'Planned', paise: plan.planned),
                          ),
                          if (plan.income > 0)
                            Expanded(
                              child: _Figure(
                                label: plan.unplanned >= 0 ? 'Left to save' : 'Over income',
                                paise: plan.unplanned.abs(),
                                color: plan.unplanned >= 0 ? c.income : c.expense,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (last != null && last.total > 0)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () => setState(() => _fill(last.toPlan())),
                      icon: const Icon(Icons.history_rounded),
                      label: Text('Use ${widget.month.previous.shortLabel} spending'),
                    ),
                  ),
                const SectionTitle('Sectors'),
                Panel(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  child: Column(
                    children: [
                      for (final cat in plannableCategories)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              IconBubble(categoryIcon(cat), color: categoryColor(cat), size: 36),
                              Gaps.w12,
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(cat.label, style: t.bodyLarge),
                                    if (last != null && last.of(cat) > 0)
                                      Text(
                                        '${widget.month.previous.shortLabel}: '
                                        '${rupees(last.of(cat), paiseDigits: false)}',
                                        style: t.bodySmall?.copyWith(color: c.muted),
                                      ),
                                  ],
                                ),
                              ),
                              SizedBox(
                                width: 120,
                                child: TextField(
                                  controller: _limits[cat],
                                  textAlign: TextAlign.end,
                                  keyboardType: const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  inputFormatters: amountFormatters,
                                  onChanged: (_) => setState(() {}),
                                  decoration: const InputDecoration(
                                    prefixText: '₹ ',
                                    hintText: '0',
                                    isDense: true,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
      bottomNavigationBar: _loading
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton.icon(
                  onPressed: _save,
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Save plan'),
                ),
              ),
            ),
    );
  }
}

/// Every payment in one sector for a month.
class SectorEntriesScreen extends ConsumerWidget {
  const SectorEntriesScreen({super.key, required this.month, required this.category});

  final YearMonth month;
  final Category category;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final entries = ref.watch(monthEntriesProvider(month)).value;
    final plan = ref.watch(planProvider(month)).value;
    final b = entries == null ? null : SpendBreakdown.of(entries);
    final list = b?.entries[category] ?? const <Entry>[];
    final spent = b?.of(category) ?? 0;
    final planned = plan?.limits[category] ?? 0;
    return Scaffold(
      appBar: AppBar(title: Text('${category.label} · ${month.shortLabel}')),
      body: b == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
              children: [
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          IconBubble(categoryIcon(category), color: categoryColor(category)),
                          Gaps.w12,
                          Expanded(
                            child: _Figure(label: 'Spent', paise: spent, color: c.expense),
                          ),
                          if (planned > 0)
                            Expanded(
                              child: _Figure(label: 'Planned', paise: planned),
                            ),
                        ],
                      ),
                      if (planned > 0) ...[
                        Gaps.h12,
                        Meter(
                          fraction: spent / planned,
                          color: _meterColor(c, category, spent, planned),
                        ),
                      ],
                    ],
                  ),
                ),
                Gaps.h8,
                Text(
                  'Tap a payment to move it to another sector.',
                  style: t.bodySmall?.copyWith(color: c.muted),
                ),
                Gaps.h8,
                if (list.isEmpty)
                  const EmptyHint(icon: Icons.receipt_long_rounded, title: 'No payments')
                else
                  Panel(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    child: Column(
                      children: [
                        for (final e in list)
                          EntryTile(e, showDate: true, onTap: () => showEntrySheet(context, e)),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}

/// One-tap sorting of the month's spends still in "Other".
class SortSpendsScreen extends ConsumerWidget {
  const SortSpendsScreen({super.key, required this.month});

  final YearMonth month;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final entries = ref.watch(monthEntriesProvider(month)).value;
    final list = (entries ?? const <Entry>[])
        .where((e) => e.kind == 'spend' && e.category == Category.other.id)
        .toList();
    return Scaffold(
      appBar: AppBar(title: Text('Sort ${month.shortLabel} spends')),
      body: entries == null
          ? const Center(child: CircularProgressIndicator())
          : list.isEmpty
          ? const EmptyHint(
              icon: Icons.task_alt_rounded,
              title: 'All sorted',
              message: 'Every spend this month has a sector.',
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
              itemCount: list.length + 1,
              separatorBuilder: (_, _) => Gaps.h8,
              itemBuilder: (context, i) {
                if (i == 0) {
                  return Text(
                    'Pick a sector for each. Hisab remembers the merchant, so its next '
                    'payments from SMS are sorted for you.',
                    style: t.bodySmall?.copyWith(color: c.muted),
                  );
                }
                final e = list[i - 1];
                return Panel(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      EntryTile(e, showDate: true, onTap: () => showEntrySheet(context, e)),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final cat in Category.spendCategories.where(
                            (x) => x != Category.other,
                          ))
                            ActionChip(
                              visualDensity: VisualDensity.compact,
                              avatar: Icon(categoryIcon(cat), size: 16, color: categoryColor(cat)),
                              label: Text(cat.label),
                              onPressed: () async {
                                final n = await ref.read(ledgerProvider).categorize(e, cat);
                                if (context.mounted) {
                                  showSnack(
                                    context,
                                    '${entryTitle(e)} → ${cat.label}'
                                    '${n > 0 ? ' · $n more like it' : ''}',
                                  );
                                }
                              },
                            ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
