import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/util/dates.dart';
import '../../data/apps.dart';
import '../../data/database.dart';
import '../../data/ledger.dart';
import '../../data/providers.dart';
import '../widgets.dart';
import 'entry_sheet.dart';

/// The app an entry was spent in, from its merchant or note.
SpendApp? entryApp(Entry e) {
  final tag = e.app;
  if (tag == '-') return null;
  if (tag != null) return appById(tag);
  return detectApp(e.merchant) ?? detectApp(e.note);
}

/// Pick the app for an entry; remembers it for the merchant.
Future<void> pickEntryApp(BuildContext context, WidgetRef ref, Entry e) async {
  final picked = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.8),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Text('Which app was this?', style: Theme.of(ctx).textTheme.titleLarge),
            if (e.merchant != null)
              Text(
                '${e.merchant} · Hisab will remember this for future payments.',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
            Gaps.h12,
            for (final g in AppGroup.values) ...[
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 6),
                child: Text(g.label, style: Theme.of(ctx).textTheme.labelLarge),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final a in spendApps.where((a) => a.group == g))
                    ChoiceChip(
                      avatar: AppBadge(a, size: 22),
                      label: Text(a.name),
                      selected: entryApp(e)?.id == a.id,
                      onSelected: (_) => Navigator.pop(ctx, a.id),
                    ),
                ],
              ),
            ],
            Gaps.h12,
            OutlinedButton(
              onPressed: () => Navigator.pop(ctx, '-'),
              child: const Text('Not an app payment'),
            ),
          ],
        ),
      ),
    ),
  );
  if (picked == null) return;
  final n = await ref.read(ledgerProvider).setEntryApp(e, picked);
  if (context.mounted) {
    showSnack(
      context,
      picked == '-'
          ? 'Marked as not an app payment'
          : 'Tagged ${appById(picked)?.name}${n > 0 ? ' · $n more from the same merchant' : ''}',
    );
  }
}

class _AppTotal {
  _AppTotal(this.app);

  final SpendApp app;
  int spent = 0;
  int refunds = 0;
  final entries = <Entry>[];

  int get net => spent - refunds;
}

Map<String, _AppTotal> _totals(List<Entry> entries) {
  final out = <String, _AppTotal>{};
  for (final e in entries) {
    final kind = EntryKind.fromId(e.kind);
    if (kind != EntryKind.spend && kind != EntryKind.income) continue;
    final app = entryApp(e);
    if (app == null) continue;
    final t = out.putIfAbsent(app.id, () => _AppTotal(app));
    t.entries.add(e);
    if (kind == EntryKind.spend) {
      t.spent += e.amount;
    } else {
      t.refunds += e.amount; // refunds / cashback from the app
    }
  }
  return out;
}

final _rangeEntriesProvider = StreamProvider.family<List<Entry>, (int, int)>(
  (ref, r) => ref
      .watch(ledgerProvider)
      .watchEntries(
        from: DateTime.fromMillisecondsSinceEpoch(r.$1),
        to: DateTime.fromMillisecondsSinceEpoch(r.$2),
      ),
);

enum SpendRange {
  month('Month'),
  m3('3 months'),
  m6('6 months'),
  year('This year'),
  all('All time');

  const SpendRange(this.label);
  final String label;
}

/// Activity → App Spends: how much went to each app, for a month or a range.
class AppSpendsView extends ConsumerStatefulWidget {
  const AppSpendsView({super.key, required this.month, required this.onPickMonth});

  /// The month picked in Activity's header (used by [SpendRange.month]).
  final YearMonth month;
  final ValueChanged<YearMonth> onPickMonth;

  @override
  ConsumerState<AppSpendsView> createState() => _AppSpendsViewState();
}

class _AppSpendsViewState extends ConsumerState<AppSpendsView> {
  SpendRange _range = SpendRange.month;

  /// [from, to) for the range and the same-length period before it.
  ({DateTime from, DateTime to, DateTime? prevFrom, String title}) _period() {
    final now = DateTime.now();
    final end = YearMonth.now().next.firstDay;
    DateTime monthsBack(int n) {
      var m = YearMonth.now();
      for (var i = 0; i < n; i++) {
        m = m.previous;
      }
      return m.firstDay;
    }

    switch (_range) {
      case SpendRange.month:
        return (
          from: widget.month.firstDay,
          to: widget.month.next.firstDay,
          prevFrom: widget.month.previous.firstDay,
          title: widget.month.label,
        );
      case SpendRange.m3:
        return (from: monthsBack(2), to: end, prevFrom: monthsBack(5), title: 'Last 3 months');
      case SpendRange.m6:
        return (from: monthsBack(5), to: end, prevFrom: monthsBack(11), title: 'Last 6 months');
      case SpendRange.year:
        return (
          from: DateTime(now.year),
          to: end,
          prevFrom: DateTime(now.year - 1),
          title: '${now.year} so far',
        );
      case SpendRange.all:
        return (from: DateTime(2000), to: end, prevFrom: null, title: 'All time');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _period();
    final now = ref
        .watch(_rangeEntriesProvider((p.from.millisecondsSinceEpoch, p.to.millisecondsSinceEpoch)))
        .value;
    final prevFrom = p.prevFrom;
    final before = prevFrom == null
        ? const <Entry>[]
        : (ref
                  .watch(
                    _rangeEntriesProvider((
                      prevFrom.millisecondsSinceEpoch,
                      p.from.millisecondsSinceEpoch,
                    )),
                  )
                  .value ??
              const <Entry>[]);
    // Trend: the last 6 months, always.
    var trendStart = YearMonth.now();
    for (var i = 0; i < 5; i++) {
      trendStart = trendStart.previous;
    }
    final trendEntries =
        ref
            .watch(
              _rangeEntriesProvider((
                trendStart.firstDay.millisecondsSinceEpoch,
                YearMonth.now().next.firstDay.millisecondsSinceEpoch,
              )),
            )
            .value ??
        const <Entry>[];
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);

    final chips = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final r in SpendRange.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(r.label),
                selected: _range == r,
                onSelected: (_) => setState(() => _range = r),
              ),
            ),
        ],
      ),
    );

    final trend = _Trend(
      start: trendStart,
      entries: trendEntries,
      selected: _range == SpendRange.month ? widget.month : null,
      onPick: (m) {
        setState(() => _range = SpendRange.month);
        widget.onPickMonth(m);
      },
    );

    if (now == null) {
      return Column(
        children: [
          chips,
          const Padding(
            padding: EdgeInsets.all(40),
            child: Center(child: CircularProgressIndicator()),
          ),
        ],
      );
    }
    final totals = _totals(now);
    final prev = _totals(before);
    final total = totals.values.fold(0, (a, x) => a + x.net);
    final prevTotal = prev.values.fold(0, (a, x) => a + x.net);
    final orders = totals.values.fold(0, (a, x) => a + x.entries.length);

    if (totals.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          chips,
          Gaps.h12,
          trend,
          _LearnCard(entries: now),
          Gaps.h12,
          Panel(
            child: EmptyHint(
              icon: Icons.apps_rounded,
              title: 'No app spends · ${p.title}',
              message:
                  'Payments to Swiggy, Zepto, Amazon, Uber, IRCTC, BookMyShow and more show up '
                  'here from bank SMS, payment notifications and WhatsApp. Past months come from '
                  'your SMS inbox (Settings → Import past SMS).',
            ),
          ),
        ],
      );
    }

    final byGroup = <AppGroup, List<_AppTotal>>{};
    for (final x in totals.values) {
      byGroup.putIfAbsent(x.app.group, () => []).add(x);
    }
    for (final l in byGroup.values) {
      l.sort((a, b) => b.net.compareTo(a.net));
    }
    int groupSum(AppGroup g) => byGroup[g]!.fold(0, (s, x) => s + x.net);
    final groups = byGroup.keys.toList()..sort((a, b) => groupSum(b).compareTo(groupSum(a)));

    final delta = total - prevTotal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        chips,
        Gaps.h12,
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFFC8019), Color(0xFFB8336A)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Spent in apps · ${p.title}',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.85)),
              ),
              Gaps.h4,
              HeroAmount(total, color: Colors.white, size: 32),
              Gaps.h8,
              Text(
                [
                  '$orders payment${orders == 1 ? '' : 's'} in ${totals.length} app${totals.length == 1 ? '' : 's'}',
                  if (prevTotal > 0)
                    '${delta >= 0 ? '▲' : '▼'} ${compactRupees(delta.abs())} vs the period before',
                ].join(' · '),
                style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12.5),
              ),
            ],
          ),
        ),
        Gaps.h12,
        trend,
        _LearnCard(entries: now),
        for (final g in groups) ...[
          SectionTitle(
            g.label,
            trailing: MoneyText(groupSum(g), paiseDigits: false, style: t.titleSmall),
          ),
          Panel(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (final (i, x) in byGroup[g]!.indexed) ...[
                  if (i > 0) const Divider(indent: 72),
                  _AppRow(
                    total: x,
                    share: total <= 0 ? 0 : x.net / total,
                    previous: prev[x.app.id]?.net ?? 0,
                    muted: c.muted,
                  ),
                ],
              ],
            ),
          ),
        ],
        Gaps.h12,
        Text(
          'Apps are recognised from the merchant name on each payment. Tap an app to see its '
          'payments.',
          textAlign: TextAlign.center,
          style: t.bodySmall?.copyWith(color: c.muted),
        ),
      ],
    );
  }
}

/// Online payments Hisab couldn't place (Razorpay, PayU, a UPI id…): tag
/// them once and every payment to that merchant follows.
class _LearnCard extends ConsumerWidget {
  const _LearnCard({required this.entries});

  final List<Entry> entries;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unknown = [
      for (final e in entries)
        if (e.kind == EntryKind.spend.id &&
            e.app == null &&
            entryApp(e) == null &&
            looksLikeOnlinePayment(e.merchant))
          e,
    ];
    if (unknown.isEmpty) return const SizedBox.shrink();
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Panel(
        color: cs.primaryContainer.withValues(alpha: 0.5),
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.psychology_rounded, color: cs.primary),
                Gaps.w8,
                Expanded(
                  child: Text(
                    '${unknown.length} online payment${unknown.length == 1 ? '' : 's'}: which app?',
                    style: t.titleSmall,
                  ),
                ),
              ],
            ),
            Text(
              'Paid through a gateway, so the app name is hidden. Tag one and Hisab learns that '
              'merchant.',
              style: t.bodySmall,
            ),
            for (final e in unknown.take(5))
              EntryTile(e, showDate: true, onTap: () => pickEntryApp(context, ref, e)),
          ],
        ),
      ),
    );
  }
}

/// Six monthly bars of app spending; tap one to open that month.
class _Trend extends ConsumerWidget {
  const _Trend({
    required this.start,
    required this.entries,
    required this.selected,
    required this.onPick,
  });

  final YearMonth start;
  final List<Entry> entries;
  final YearMonth? selected;
  final ValueChanged<YearMonth> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final cs = Theme.of(context).colorScheme;
    final hidden = ref.watch(hideAmountsProvider);
    final months = <YearMonth>[];
    var m = start;
    for (var i = 0; i < 6; i++) {
      months.add(m);
      m = m.next;
    }
    final sums = {for (final x in months) x: 0};
    for (final e in entries) {
      if (e.kind != EntryKind.spend.id || entryApp(e) == null) continue;
      final ym = YearMonth.of(DateTime.fromMillisecondsSinceEpoch(e.at));
      if (sums.containsKey(ym)) sums[ym] = sums[ym]! + e.amount;
    }
    final maxV = sums.values.fold(0, (a, v) => v > a ? v : a);
    return Panel(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Last 6 months', style: t.labelLarge?.copyWith(color: c.muted)),
          Gaps.h12,
          SizedBox(
            height: 130,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final x in months)
                  Expanded(
                    child: Semantics(
                      label: '${x.label}: ${rupees(sums[x]!, paiseDigits: false)} in apps',
                      button: true,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => onPick(x),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Text(
                                hidden || sums[x] == 0 ? '' : compactRupees(sums[x]!),
                                style: t.labelSmall?.copyWith(
                                  color: x == selected ? cs.primary : c.muted,
                                  fontWeight: x == selected ? FontWeight.w700 : null,
                                ),
                              ),
                              Gaps.h4,
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 250),
                                height: maxV == 0
                                    ? 2
                                    : (80 * sums[x]! / maxV).clamp(2, 80).toDouble(),
                                decoration: BoxDecoration(
                                  color: x == selected
                                      ? cs.primary
                                      : cs.primary.withValues(alpha: 0.35),
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(4),
                                  ),
                                ),
                              ),
                              Gaps.h4,
                              Text(
                                x.shortLabel,
                                style: t.labelSmall?.copyWith(
                                  color: x == selected ? cs.primary : c.muted,
                                  fontWeight: x == selected ? FontWeight.w700 : null,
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

class AppBadge extends StatelessWidget {
  const AppBadge(this.app, {super.key, this.size = 42});

  final SpendApp app;
  final double size;

  @override
  Widget build(BuildContext context) {
    final words = app.name.split(' ');
    final code = words.length > 1 ? '${words[0][0]}${words[1][0]}' : app.name.substring(0, 2);
    final light = app.color.computeLuminance() > 0.5;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: app.color, borderRadius: BorderRadius.circular(size * 0.3)),
      child: Text(
        code.toUpperCase(),
        style: TextStyle(
          color: light ? Colors.black : Colors.white,
          fontWeight: FontWeight.w800,
          fontSize: size * 0.34,
        ),
      ),
    );
  }
}

class _AppRow extends StatelessWidget {
  const _AppRow({
    required this.total,
    required this.share,
    required this.previous,
    required this.muted,
  });

  final _AppTotal total;
  final double share;
  final int previous;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final n = total.entries.where((e) => e.kind == EntryKind.spend.id).length;
    final avg = n == 0 ? 0 : total.spent ~/ n;
    final change = total.net - previous;
    return InkWell(
      onTap: () => _showEntries(context, total),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            AppBadge(total.app),
            Gaps.w12,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(total.app.name, style: t.titleSmall),
                  Gaps.h4,
                  Text(
                    [
                      '$n order${n == 1 ? '' : 's'}',
                      if (n > 1) 'avg ${rupees(avg, paiseDigits: false)}',
                      if (total.refunds > 0)
                        '${rupees(total.refunds, paiseDigits: false)} refunded',
                    ].join(' · '),
                    style: t.bodySmall?.copyWith(color: muted),
                  ),
                  Gaps.h8,
                  Meter(fraction: share, color: total.app.color, height: 4),
                ],
              ),
            ),
            Gaps.w12,
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                MoneyText(total.net, paiseDigits: false, style: t.titleSmall),
                if (previous > 0 && change != 0)
                  Text(
                    '${change > 0 ? '▲' : '▼'} ${compactRupees(change.abs())}',
                    style: t.labelSmall?.copyWith(color: change > 0 ? c.expense : c.income),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static void _showEntries(BuildContext context, _AppTotal total) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.8),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              Row(
                children: [
                  AppBadge(total.app, size: 36),
                  Gaps.w12,
                  Expanded(child: Text(total.app.name, style: Theme.of(ctx).textTheme.titleLarge)),
                  MoneyText(
                    total.net,
                    paiseDigits: false,
                    style: Theme.of(ctx).textTheme.titleMedium,
                  ),
                ],
              ),
              Gaps.h8,
              for (final e in total.entries)
                EntryTile(
                  e,
                  showDate: true,
                  onTap: () {
                    Navigator.pop(ctx);
                    showEntrySheet(context, e);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}
