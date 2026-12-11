import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/util/dates.dart';
import '../../data/database.dart';
import '../../data/ledger.dart';
import '../../data/providers.dart';
import '../chrome.dart';
import '../plan/plan_view.dart';
import '../report/monthly_report.dart';
import '../widgets.dart';
import 'app_spends.dart';
import 'entry_sheet.dart';

enum _Filter { all, spent, added, auto, moves }

enum _View { timeline, apps, plan }

class ActivityScreen extends ConsumerStatefulWidget {
  const ActivityScreen({super.key});

  @override
  ConsumerState<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends ConsumerState<ActivityScreen> {
  YearMonth _month = YearMonth.now();
  _Filter _filter = _Filter.all;

  _View _view = _View.timeline;

  /// `all`, `bank`, `card`, or one account as `bank:3` / `card:2`.
  String _account = 'all';

  bool _inAccount(Entry e) {
    if (_account == 'all') return true;
    final parts = _account.split(':');
    final type = parts.first;
    final id = parts.length == 2 ? int.tryParse(parts[1]) : null;
    bool side(String? t, int? i) => t == type && (id == null || i == id);
    return side(e.fromType, e.fromId) || side(e.toType, e.toId);
  }

  bool _keep(Entry e) {
    final k = EntryKind.fromId(e.kind);
    return switch (_filter) {
      _Filter.all => true,
      _Filter.spent => k == EntryKind.spend,
      _Filter.added => k == EntryKind.income,
      _Filter.auto => e.source != 'manual',
      _Filter.moves => k != EntryKind.spend && k != EntryKind.income,
    };
  }

  @override
  Widget build(BuildContext context) {
    final everything = ref.watch(monthEntriesProvider(_month)).value;
    final banks = ref.watch(banksProvider).value ?? const <Bank>[];
    final cards = ref.watch(cardsProvider).value ?? const <CreditCard>[];
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    // An account deleted while selected falls back to all.
    final known = {
      'all',
      'bank',
      'card',
      for (final b in banks) 'bank:${b.id}',
      for (final card in cards) 'card:${card.id}',
    };
    if (!known.contains(_account) && (banks.isNotEmpty || cards.isNotEmpty)) _account = 'all';
    final all = everything?.where(_inAccount).toList();
    var spent = 0;
    var added = 0;
    for (final e in all ?? const <Entry>[]) {
      final k = EntryKind.fromId(e.kind);
      if (k == EntryKind.spend) spent += e.amount;
      if (k == EntryKind.income) added += e.amount;
    }
    final entries = (all ?? const <Entry>[]).where(_keep).toList();
    final groups = <DateTime, List<Entry>>{};
    for (final e in entries) {
      final d = entryTime(e);
      groups.putIfAbsent(DateTime(d.year, d.month, d.day), () => []).add(e);
    }
    final isCurrent = _month == YearMonth.now();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              sliver: SliverList.list(
                children: [
                  ScreenHeader(
                    accent: tabAccents[1],
                    eyebrow: 'Money in & out',
                    title: 'Activity',
                    actions: [
                      IconButton(
                        tooltip: 'Monthly report',
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => MonthlyReportScreen(month: _month),
                          ),
                        ),
                        icon: const Icon(Icons.bar_chart_rounded),
                      ),
                      GlassPill(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              onPressed: () => setState(() => _month = _month.previous),
                              icon: const Icon(Icons.chevron_left_rounded),
                            ),
                            Text(_month.label, style: t.titleSmall),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              onPressed: isCurrent
                                  ? null
                                  : () => setState(() => _month = _month.next),
                              icon: const Icon(Icons.chevron_right_rounded),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Gaps.h8,
                  SegmentedButton<_View>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: _View.timeline,
                        icon: Icon(Icons.view_agenda_rounded),
                        label: Text('Timeline'),
                      ),
                      ButtonSegment(
                        value: _View.apps,
                        icon: Icon(Icons.apps_rounded),
                        label: Text('Apps'),
                      ),
                      ButtonSegment(
                        value: _View.plan,
                        icon: Icon(Icons.pie_chart_rounded),
                        label: Text('Plan'),
                      ),
                    ],
                    selected: {_view},
                    onSelectionChanged: (v) => setState(() => _view = v.first),
                  ),
                  Gaps.h12,
                  if (_view == _View.timeline) ...[
                    Row(
                      children: [
                        Expanded(
                          child: _Total(label: 'Spent', paise: spent, color: c.expense),
                        ),
                        Gaps.w12,
                        Expanded(
                          child: _Total(label: 'Money added', paise: added, color: c.income),
                        ),
                      ],
                    ),
                    Gaps.h12,
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final (f, label) in const [
                            (_Filter.all, 'All'),
                            (_Filter.spent, 'Spent'),
                            (_Filter.added, 'Added'),
                            (_Filter.auto, 'Auto-tracked'),
                            (_Filter.moves, 'Bills & moves'),
                          ])
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: FilterChip(
                                label: Text(label),
                                selected: _filter == f,
                                onSelected: (_) => setState(() => _filter = f),
                              ),
                            ),
                        ],
                      ),
                    ),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final (key, icon, label) in [
                            ('all', Icons.all_inclusive_rounded, 'All accounts'),
                            ('bank', Icons.account_balance_rounded, 'Bank accounts'),
                            ('card', Icons.credit_card_rounded, 'Credit cards'),
                            for (final b in banks)
                              ('bank:${b.id}', Icons.account_balance_outlined, b.name),
                            for (final card in cards)
                              (
                                'card:${card.id}',
                                Icons.credit_card_outlined,
                                '${card.name} ••${card.last4}',
                              ),
                          ])
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                avatar: Icon(icon, size: 18),
                                label: Text(label),
                                selected: _account == key,
                                onSelected: (_) => setState(() => _account = key),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Gaps.h8,
                  ],
                ],
              ),
            ),
            if (_view == _View.plan)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
                sliver: SliverToBoxAdapter(child: PlanView(month: _month)),
              )
            else if (_view == _View.apps)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
                sliver: SliverToBoxAdapter(
                  child: AppSpendsView(
                    month: _month,
                    onPickMonth: (m) => setState(() => _month = m),
                  ),
                ),
              )
            else if (all == null)
              const SliverFillRemaining(child: Center(child: CircularProgressIndicator()))
            else if (entries.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyHint(
                  icon: Icons.receipt_long_rounded,
                  title: 'No entries',
                  message: 'Nothing recorded for this month and these filters.',
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
                sliver: SliverList.builder(
                  itemCount: groups.length,
                  itemBuilder: (context, i) {
                    final day = groups.keys.elementAt(i);
                    final items = groups[day]!;
                    final daySpent = items
                        .where((e) => e.kind == EntryKind.spend.id)
                        .fold(0, (a, e) => a + e.amount);
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _dayLabel(day),
                                  style: t.labelLarge?.copyWith(color: c.muted),
                                ),
                              ),
                              if (daySpent > 0)
                                MoneyText(
                                  -daySpent,
                                  paiseDigits: false,
                                  style: t.labelLarge?.copyWith(color: c.muted),
                                ),
                            ],
                          ),
                        ),
                        Panel(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          child: Column(
                            children: [
                              for (final e in items)
                                EntryTile(e, onTap: () => showEntrySheet(context, e)),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  static String _dayLabel(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (d == today) return 'Today';
    if (d == today.subtract(const Duration(days: 1))) return 'Yesterday';
    return DateFormat('EEEE, d MMM').format(d);
  }
}

class _Total extends StatelessWidget {
  const _Total({required this.label, required this.paise, required this.color});

  final String label;
  final int paise;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Panel(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              Gaps.w8,
              Text(label, style: t.labelLarge),
            ],
          ),
          Gaps.h8,
          MoneyText(paise, paiseDigits: false, style: t.titleLarge),
        ],
      ),
    );
  }
}
