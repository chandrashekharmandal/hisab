import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/providers.dart';
import '../../data/split_repo.dart';
import '../chrome.dart';
import '../widgets.dart';
import 'bill_form.dart';
import 'lend_settle.dart';
import 'split_common.dart';
import 'split_pages.dart';

class SplitScreen extends ConsumerStatefulWidget {
  const SplitScreen({super.key});

  @override
  ConsumerState<SplitScreen> createState() => _SplitScreenState();
}

class _SplitScreenState extends ConsumerState<SplitScreen> {
  int _tab = 0;

  void _push(Widget w) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => w));

  @override
  Widget build(BuildContext context) {
    final d = ref.watch(splitProvider).value;
    final c = HisabColors.of(context);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: d == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                children: [
                  ScreenHeader(
                    accent: tabAccents[3],
                    eyebrow: 'Friends & groups',
                    title: 'Split',
                    actions: [
                      HeaderAction(
                        tooltip: 'Add friend',
                        onPressed: () => showPersonSheet(context, ref),
                        icon: Icons.person_add_rounded,
                      ),
                      HeaderAction(
                        tooltip: 'New group',
                        onPressed: () => _push(const GroupFormScreen()),
                        icon: Icons.group_add_rounded,
                      ),
                    ],
                  ),
                  Gaps.h16,
                  _Summary(d),
                  Gaps.h12,
                  Row(
                    children: [
                      Expanded(
                        child: _Action(
                          icon: Icons.receipt_long_rounded,
                          label: 'Add expense',
                          color: Theme.of(context).colorScheme.primary,
                          onTap: () => _push(const BillFormScreen()),
                        ),
                      ),
                      Gaps.w8,
                      Expanded(
                        child: _Action(
                          icon: Icons.call_made_rounded,
                          label: 'I gave',
                          color: c.income,
                          onTap: () => _push(const LendFormScreen()),
                        ),
                      ),
                      Gaps.w8,
                      Expanded(
                        child: _Action(
                          icon: Icons.call_received_rounded,
                          label: 'I took',
                          color: c.warn,
                          onTap: () => _push(const LendFormScreen(gave: false)),
                        ),
                      ),
                    ],
                  ),
                  Gaps.h16,
                  SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(value: 0, label: Text('Friends · ${d.friends.length}')),
                      ButtonSegment(value: 1, label: Text('Groups · ${d.groups.length}')),
                      const ButtonSegment(value: 2, label: Text('Activity')),
                    ],
                    selected: {_tab},
                    onSelectionChanged: (s) => setState(() => _tab = s.first),
                  ),
                  Gaps.h12,
                  switch (_tab) {
                    0 => _Friends(d),
                    1 => _Groups(d),
                    _ => _Activity(d),
                  },
                ],
              ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary(this.d);

  final SplitData d;

  @override
  Widget build(BuildContext context) {
    final owed = d.owedToMe;
    final owe = d.iOwe;
    final net = owed - owe;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0E8A6A), Color(0xFF0B4F6C)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            net == 0
                ? 'You’re all settled up'
                : net > 0
                ? 'Overall, you are owed'
                : 'Overall, you owe',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.85)),
          ),
          if (net != 0) HeroAmount(net.abs(), color: Colors.white, size: 34),
          Gaps.h12,
          Row(
            children: [
              Expanded(child: _Pill('You get back', owed)),
              Gaps.w12,
              Expanded(child: _Pill('You owe', owe)),
            ],
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.label, this.paise);

  final String label;
  final int paise;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 12)),
        Gaps.h4,
        MoneyText(
          paise,
          paiseDigits: false,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 17),
        ),
      ],
    ),
  );
}

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: color.withValues(alpha: dark ? 0.18 : 0.1),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Column(
            children: [
              Icon(icon, color: color),
              Gaps.h4,
              Text(label, style: Theme.of(context).textTheme.labelLarge),
            ],
          ),
        ),
      ),
    );
  }
}

class _Friends extends ConsumerWidget {
  const _Friends(this.d);

  final SplitData d;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final friends = d.friends.toList()
      ..sort((a, b) => d.balanceWith(b.id).abs().compareTo(d.balanceWith(a.id).abs()));
    if (friends.isEmpty) {
      return Panel(
        child: EmptyHint(
          icon: Icons.people_alt_rounded,
          title: 'No friends yet',
          message: 'Add the people you share bills with, or lend money to.',
          action: 'Add friend',
          onAction: () => showPersonSheet(context, ref),
        ),
      );
    }
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    return Panel(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: [
          for (final (i, f) in friends.indexed) ...[
            if (i > 0) const Divider(indent: 72),
            ListTile(
              onTap: () =>
                  Navigator.of(context)
                      .push(MaterialPageRoute<void>(builder: (_) => FriendScreen(personId: f.id))),
              leading: PersonAvatar(name: f.name, id: f.id),
              title: Text(f.name, style: t.titleSmall),
              subtitle: () {
                final due = d.openLends(f.id).where((b) => b.dueAt != null).toList();
                if (due.isEmpty) return null;
                final next = due.map((b) => b.dueAt!).reduce((a, b) => a < b ? a : b);
                final days = DateTime.fromMillisecondsSinceEpoch(next)
                    .difference(DateTime.now())
                    .inDays;
                return Text(
                  days < 0 ? 'Return overdue' : 'Return due in $days days',
                  style: t.bodySmall?.copyWith(color: days < 0 ? c.expense : c.muted),
                );
              }(),
              trailing: BalanceLabel(d.balanceWith(f.id)),
            ),
          ],
        ],
      ),
    );
  }
}

class _Groups extends StatelessWidget {
  const _Groups(this.d);

  final SplitData d;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    if (d.groups.isEmpty) {
      return Panel(
        child: EmptyHint(
          icon: Icons.groups_rounded,
          title: 'No groups yet',
          message: 'Make one for a trip, your flat or a regular dinner gang.',
          action: 'New group',
          onAction: () =>
              Navigator.of(context)
                  .push(MaterialPageRoute<void>(builder: (_) => const GroupFormScreen())),
        ),
      );
    }
    return Column(
      children: [
        for (final g in d.groups)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Panel(
              onTap: () =>
                  Navigator.of(context)
                      .push(MaterialPageRoute<void>(builder: (_) => GroupScreen(groupId: g.id))),
              child: Row(
                children: [
                  IconBubble(
                    GroupKind.fromId(g.kind).icon,
                    color: GroupKind.fromId(g.kind).color,
                    size: 48,
                  ),
                  Gaps.w12,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(g.name, style: t.titleSmall),
                        Text(
                          '${(d.members[g.id] ?? const <int>[]).length} people · '
                          '${rupees(d.groupSpent(g.id), paiseDigits: false)} spent',
                          style: t.bodySmall?.copyWith(color: c.muted),
                        ),
                      ],
                    ),
                  ),
                  BalanceLabel(d.groupNets(g.id)[d.me.id] ?? 0, positive: 'you get back'),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Activity extends StatelessWidget {
  const _Activity(this.d);

  final SplitData d;

  @override
  Widget build(BuildContext context) {
    if (d.bills.isEmpty) {
      return const Panel(
        child: EmptyHint(
          icon: Icons.receipt_long_rounded,
          title: 'No activity yet',
          message: 'Expenses, payments and money lent or borrowed show up here.',
        ),
      );
    }
    return BillList(bills: d.bills, data: d, onTap: (b) => showBillSheet(context, b));
  }
}
