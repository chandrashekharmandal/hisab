import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../data/split_math.dart';
import '../../data/split_repo.dart';
import '../widgets.dart';
import 'bill_form.dart';
import 'lend_settle.dart';
import 'split_common.dart';

void _push(BuildContext context, Widget w) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => w));

// ------------------------------------------------------------------ bill

Future<void> showBillSheet(BuildContext context, SplitBill bill) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  builder: (_) => _BillSheet(bill.id),
);

class _BillSheet extends ConsumerWidget {
  const _BillSheet(this.billId);

  final int billId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(splitProvider).value;
    final b = d?.bills.where((x) => x.id == billId).firstOrNull;
    if (d == null || b == null) return const SizedBox(height: 120);
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final shares = d.shares[b.id] ?? const <SplitShare>[];
    final g = d.group(b.groupId);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          children: [
            Center(child: IconBubble(billIcon(b), color: billColor(b), size: 56)),
            Gaps.h12,
            Text(b.title, textAlign: TextAlign.center, style: t.titleLarge),
            Center(child: MoneyText(b.amount, style: t.headlineMedium)),
            Text(
              [
                DateFormat('EEE, d MMM yyyy').format(DateTime.fromMillisecondsSinceEpoch(b.at)),
                if (g != null) g.name,
                if (b.kind == 'expense')
                  'split ${SplitMethod.fromId(b.method).label.toLowerCase()}',
              ].join(' · '),
              textAlign: TextAlign.center,
              style: t.bodySmall?.copyWith(color: c.muted),
            ),
            if (b.dueAt != null)
              Text(
                'Return by ${DateFormat('d MMM yyyy').format(DateTime.fromMillisecondsSinceEpoch(b.dueAt!))}',
                textAlign: TextAlign.center,
                style: t.bodySmall?.copyWith(color: c.warn),
              ),
            Gaps.h16,
            for (final s in shares)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    PersonAvatar(name: d.name(s.personId), id: s.personId, size: 34),
                    Gaps.w12,
                    Expanded(
                      child: Text(
                        [
                          if (s.paid > 0) '${d.name(s.personId)} paid ${rupees(s.paid)}',
                          if (s.owed > 0)
                            '${s.personId == d.me.id ? 'your' : '${d.name(s.personId)}’s'} share ${rupees(s.owed)}',
                        ].join(' · '),
                        style: t.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
            if (d.debtsOf(b).isNotEmpty && b.kind == 'expense') ...[
              const Divider(height: 24),
              for (final tr in d.debtsOf(b))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Text(
                    '${d.name(tr.from)} ${tr.from == d.me.id ? 'owe' : 'owes'} ${d.name(tr.to)} ${rupees(tr.amount)}',
                    style: t.bodySmall?.copyWith(color: c.muted),
                  ),
                ),
            ],
            if (b.note != null) ...[Gaps.h12, Text(b.note!, style: t.bodyMedium)],
            if (b.entryId != null) ...[
              Gaps.h8,
              Row(
                children: [
                  Icon(Icons.link_rounded, size: 16, color: c.muted),
                  Gaps.w4,
                  Text(
                    'Also recorded in your accounts',
                    style: t.bodySmall?.copyWith(color: c.muted),
                  ),
                ],
              ),
            ],
            Gaps.h20,
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      if (!await confirm(context, title: 'Delete “${b.title}”?')) return;
                      await ref.read(splitRepoProvider).deleteBill(b);
                      if (context.mounted) Navigator.pop(context);
                    },
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: const Text('Delete'),
                  ),
                ),
                if (b.kind != 'payment') ...[
                  Gaps.w12,
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        _push(
                          context,
                          b.kind == 'lend'
                              ? LendFormScreen(existing: b)
                              : BillFormScreen(existing: b),
                        );
                      },
                      icon: const Icon(Icons.edit_rounded),
                      label: const Text('Edit'),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ friend

class FriendScreen extends ConsumerWidget {
  const FriendScreen({super.key, required this.personId});

  final int personId;

  String _reminder(SplitData d, Person p, int balance) {
    final lines = <String>[
      for (final b in d.billsWith(p.id).take(8))
        if (d.billBalanceWith(b, p.id) != 0)
          '• ${b.title}: ${rupees(d.billBalanceWith(b, p.id).abs(), paiseDigits: false)}',
    ];
    return balance > 0
        ? 'Hi ${p.name}, a gentle reminder: you owe me ${rupees(balance)}.\n${lines.join('\n')}\nThanks!'
        : 'Hi ${p.name}, I owe you ${rupees(-balance)}. Will settle soon.\n${lines.join('\n')}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(splitProvider).value;
    final p = d?.person(personId);
    if (d == null) return const MissingPage(loading: true);
    if (p == null) return const MissingPage(message: 'This friend was removed.');
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final balance = d.balanceWith(p.id);
    final bills = d.billsWith(p.id);
    final sharedGroups = d.groups
        .where((g) => (d.members[g.id] ?? const <int>[]).contains(p.id))
        .toList();
    final lends = bills.where((b) => b.kind == 'lend').toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(p.name),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'edit') await showPersonSheet(context, ref, existing: p);
              if (v == 'delete' && context.mounted) {
                final ok = await confirm(
                  context,
                  title: 'Remove ${p.name}?',
                  message: bills.isEmpty
                      ? null
                      : 'They have shared bills, so they’ll be hidden but the history stays.',
                );
                if (!ok) return;
                await ref.read(splitRepoProvider).deletePerson(p.id);
                if (context.mounted) Navigator.pop(context);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Edit')),
              PopupMenuItem(value: 'delete', child: Text('Remove')),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
        children: [
          Panel(
            child: Column(
              children: [
                PersonAvatar(name: p.name, id: p.id, size: 64),
                Gaps.h8,
                if (p.phone.isNotEmpty) Text(p.phone, style: t.bodySmall?.copyWith(color: c.muted)),
                Gaps.h8,
                balance == 0
                    ? Text('All settled up', style: t.titleMedium?.copyWith(color: c.income))
                    : Column(
                        children: [
                          Text(
                            balance > 0 ? '${p.name} owes you' : 'You owe ${p.name}',
                            style: t.bodyMedium,
                          ),
                          MoneyText(
                            balance.abs(),
                            style: t.headlineMedium?.copyWith(
                              color: balance > 0 ? c.income : c.warn,
                            ),
                          ),
                        ],
                      ),
                Gaps.h16,
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: balance == 0
                            ? null
                            : () => showSettleUpSheet(
                                context,
                                ref,
                                from: balance > 0 ? p.id : d.me.id,
                                to: balance > 0 ? d.me.id : p.id,
                                amount: balance.abs(),
                              ),
                        icon: const Icon(Icons.handshake_rounded),
                        label: const Text('Settle up'),
                      ),
                    ),
                    Gaps.w8,
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: balance == 0
                            ? null
                            : () => copyText(context, _reminder(d, p, balance), 'Reminder'),
                        icon: const Icon(Icons.notifications_active_rounded),
                        label: const Text('Remind'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Gaps.h12,
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () => _push(context, BillFormScreen(friendId: p.id)),
                  icon: const Icon(Icons.receipt_long_rounded),
                  label: const Text('Add expense'),
                ),
              ),
              Gaps.w8,
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () => _push(context, LendFormScreen(personId: p.id)),
                  icon: const Icon(Icons.swap_horiz_rounded),
                  label: const Text('Lend / borrow'),
                ),
              ),
            ],
          ),
          if (sharedGroups.isNotEmpty) ...[
            const SectionTitle('Shared groups'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final g in sharedGroups)
                  ActionChip(
                    avatar: Icon(GroupKind.fromId(g.kind).icon, size: 18),
                    label: Text(g.name),
                    onPressed: () => _push(context, GroupScreen(groupId: g.id)),
                  ),
              ],
            ),
          ],
          if (lends.isNotEmpty) ...[
            const SectionTitle('Money given & taken'),
            Panel(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Column(
                children: [
                  for (final b in lends)
                    BillTile(b, data: d, onTap: () => showBillSheet(context, b), showGroup: false),
                ],
              ),
            ),
          ],
          const SectionTitle('All shared activity'),
          if (bills.isEmpty)
            const Panel(
              child: EmptyHint(icon: Icons.receipt_long_rounded, title: 'Nothing shared yet'),
            )
          else
            BillList(bills: bills, data: d, onTap: (b) => showBillSheet(context, b)),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ group

class GroupScreen extends ConsumerWidget {
  const GroupScreen({super.key, required this.groupId});

  final int groupId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(splitProvider).value;
    final g = d?.group(groupId);
    if (d == null) return const MissingPage(loading: true);
    if (g == null) return const MissingPage(message: 'This group was deleted.');
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final kind = GroupKind.fromId(g.kind);
    final nets = d.groupNets(g.id);
    final myNet = nets[d.me.id] ?? 0;
    final settle = d.groupSettlements(g.id);
    final bills = d.groupBills(g.id);
    final members = d.members[g.id] ?? <int>[d.me.id];
    return Scaffold(
      appBar: AppBar(
        title: Text(g.name),
        actions: [
          IconButton(
            tooltip: 'Group settings',
            onPressed: () => _push(context, GroupFormScreen(existing: g)),
            icon: const Icon(Icons.settings_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'group-add',
        onPressed: () => _push(context, BillFormScreen(groupId: g.id)),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add expense'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [kind.color, Color.lerp(kind.color, Colors.black, 0.45)!],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(kind.icon, color: Colors.white),
                    Gaps.w8,
                    Text(
                      '${kind.label} · ${members.length} people',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.85)),
                    ),
                  ],
                ),
                Gaps.h12,
                Text(
                  myNet == 0
                      ? 'You are settled up'
                      : myNet > 0
                      ? 'You are owed'
                      : 'You owe',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.85)),
                ),
                if (myNet != 0) HeroAmount(myNet.abs(), color: Colors.white, size: 32),
                Gaps.h12,
                Row(
                  children: [
                    Expanded(child: _MiniStat('Group spent', d.groupSpent(g.id))),
                    Expanded(child: _MiniStat('Your share', d.myGroupShare(g.id))),
                  ],
                ),
              ],
            ),
          ),
          const SectionTitle('Balances'),
          Panel(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (final id in members)
                  ListTile(
                    leading: PersonAvatar(name: d.name(id), id: id, size: 36),
                    title: Text(d.name(id)),
                    trailing: Builder(
                      builder: (_) {
                        final n = nets[id] ?? 0;
                        if (n == 0) {
                          return Text('settled', style: t.labelLarge?.copyWith(color: c.muted));
                        }
                        return Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              n > 0 ? 'gets back' : 'owes',
                              style: t.labelSmall?.copyWith(color: n > 0 ? c.income : c.warn),
                            ),
                            MoneyText(
                              n.abs(),
                              style: t.titleSmall?.copyWith(color: n > 0 ? c.income : c.warn),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
          if (settle.isNotEmpty) ...[
            SectionTitle(
              g.simplify ? 'Settle up (simplified)' : 'Settle up',
              trailing: Text(
                '${settle.length} payment${settle.length == 1 ? '' : 's'}',
                style: t.bodySmall?.copyWith(color: c.muted),
              ),
            ),
            Panel(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  for (final tr in settle)
                    ListTile(
                      leading: const Icon(Icons.arrow_forward_rounded),
                      title: Text('${d.name(tr.from)} → ${d.name(tr.to)}'),
                      subtitle: Text(rupees(tr.amount)),
                      trailing: TextButton(
                        onPressed: () => showSettleUpSheet(
                          context,
                          ref,
                          from: tr.from,
                          to: tr.to,
                          amount: tr.amount,
                          groupId: g.id,
                        ),
                        child: const Text('Record'),
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SectionTitle('Expenses'),
          if (bills.isEmpty)
            Panel(
              child: EmptyHint(
                icon: Icons.receipt_long_rounded,
                title: 'No expenses yet',
                action: 'Add the first one',
                onAction: () => _push(context, BillFormScreen(groupId: g.id)),
              ),
            )
          else
            BillList(
              bills: bills,
              data: d,
              showGroup: false,
              onTap: (b) => showBillSheet(context, b),
            ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat(this.label, this.paise);

  final String label;
  final int paise;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 12)),
      MoneyText(
        paise,
        paiseDigits: false,
        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 17),
      ),
    ],
  );
}

class GroupFormScreen extends ConsumerStatefulWidget {
  const GroupFormScreen({super.key, this.existing});

  final SplitGroup? existing;

  @override
  ConsumerState<GroupFormScreen> createState() => _GroupFormState();
}

class _GroupFormState extends ConsumerState<GroupFormScreen> {
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late GroupKind _kind = GroupKind.fromId(widget.existing?.kind ?? 'trip');
  late bool _simplify = widget.existing?.simplify ?? true;
  Set<int>? _members;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = ref.watch(splitProvider).value;
    if (d == null) return const MissingPage(loading: true);
    final e = widget.existing;
    _members ??= {...(e == null ? const <int>[] : (d.members[e.id] ?? const <int>[]))}
      ..remove(d.me.id);
    final members = _members!;
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(e == null ? 'New group' : 'Group settings'),
        actions: [
          if (e != null)
            IconButton(
              tooltip: 'Delete group',
              onPressed: () async {
                final ok = await confirm(
                  context,
                  title: 'Delete ${e.name}?',
                  message: 'All its expenses and payments are deleted too.',
                );
                if (!ok) return;
                await ref.read(splitRepoProvider).deleteGroup(e.id);
                if (context.mounted) {
                  Navigator.of(context)
                    ..pop()
                    ..pop();
                }
              },
              icon: const Icon(Icons.delete_outline_rounded),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
        children: [
          TextField(
            controller: _name,
            autofocus: e == null,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Group name', hintText: 'e.g. Goa trip'),
          ),
          Gaps.h16,
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final k in GroupKind.values)
                ChoiceChip(
                  avatar: Icon(k.icon, size: 18, color: k.color),
                  label: Text(k.label),
                  selected: _kind == k,
                  onSelected: (_) => setState(() => _kind = k),
                ),
            ],
          ),
          Gaps.h16,
          Text('Members (you’re always in)', style: t.labelLarge),
          Gaps.h8,
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in d.friends)
                FilterChip(
                  avatar: PersonAvatar(name: f.name, id: f.id, size: 22),
                  label: Text(f.name),
                  selected: members.contains(f.id),
                  onSelected: (on) => setState(() => on ? members.add(f.id) : members.remove(f.id)),
                ),
              ActionChip(
                avatar: const Icon(Icons.person_add_rounded, size: 18),
                label: const Text('New friend'),
                onPressed: () async {
                  final id = await showPersonSheet(context, ref);
                  if (id != null) setState(() => members.add(id));
                },
              ),
            ],
          ),
          Gaps.h16,
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _simplify,
            onChanged: (v) => setState(() => _simplify = v),
            title: const Text('Simplify group debts'),
            subtitle: const Text(
              'Suggest the fewest payments to settle everyone (e.g. A pays C directly instead '
              'of A→B→C). Totals don’t change.',
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            onPressed: () async {
              if (_name.text.trim().isEmpty) return showSnack(context, 'Name the group');
              if (members.isEmpty) return showSnack(context, 'Add at least one friend');
              final id = await ref
                  .read(splitRepoProvider)
                  .saveGroup(
                    id: e?.id,
                    name: _name.text,
                    kind: _kind.id,
                    simplify: _simplify,
                    memberIds: members.toList(),
                  );
              if (!context.mounted) return;
              if (e == null) {
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute<void>(builder: (_) => GroupScreen(groupId: id)),
                );
              } else {
                Navigator.pop(context);
              }
            },
            child: Text(e == null ? 'Create group' : 'Save'),
          ),
        ),
      ),
    );
  }
}
