import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/categories.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../data/split_repo.dart';
import '../widgets.dart';

enum GroupKind {
  trip('trip', 'Trip', Icons.flight_takeoff_rounded, Color(0xFF2F80ED)),
  home('home', 'Home', Icons.home_rounded, Color(0xFF21A365)),
  couple('couple', 'Couple', Icons.favorite_rounded, Color(0xFFE5484D)),
  friends('friends', 'Friends', Icons.groups_rounded, Color(0xFF8E5BD8)),
  work('work', 'Work', Icons.work_rounded, Color(0xFF0091AD)),
  other('other', 'Other', Icons.category_rounded, Color(0xFF78809A));

  const GroupKind(this.id, this.label, this.icon, this.color);
  final String id;
  final String label;
  final IconData icon;
  final Color color;

  static GroupKind fromId(String? id) =>
      values.firstWhere((k) => k.id == id, orElse: () => GroupKind.other);
}

const _avatarColors = [
  Color(0xFF4F46E5),
  Color(0xFFE5484D),
  Color(0xFF21A365),
  Color(0xFFF2711C),
  Color(0xFF0091AD),
  Color(0xFFD9487D),
  Color(0xFF8E5BD8),
  Color(0xFFB7791F),
];

class PersonAvatar extends StatelessWidget {
  const PersonAvatar({super.key, required this.name, required this.id, this.size = 40});

  final String name;
  final int id;
  final double size;

  @override
  Widget build(BuildContext context) {
    final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final initials = words.isEmpty
        ? '?'
        : words.take(2).map((w) => w.characters.first.toUpperCase()).join();
    final color = _avatarColors[id % _avatarColors.length];
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: color.withValues(alpha: 0.16),
      child: Text(
        initials,
        style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: size * 0.36),
      ),
    );
  }
}

/// "owes you ₹500" / "you owe ₹200" / "settled up".
class BalanceLabel extends ConsumerWidget {
  const BalanceLabel(
    this.amount, {
    super.key,
    this.align = CrossAxisAlignment.end,
    this.big = false,
    this.positive = 'owes you',
    this.negative = 'you owe',
  });

  /// + they owe you, − you owe them.
  final int amount;
  final CrossAxisAlignment align;
  final bool big;
  final String positive;
  final String negative;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = HisabColors.of(context);
    final t = Theme.of(context).textTheme;
    if (amount == 0) {
      return Text('settled up', style: t.labelLarge?.copyWith(color: c.muted));
    }
    final owesYou = amount > 0;
    final color = owesYou ? c.income : c.warn;
    return Column(
      crossAxisAlignment: align,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(owesYou ? positive : negative, style: t.labelSmall?.copyWith(color: color)),
        MoneyText(
          amount.abs(),
          style: (big ? t.headlineSmall : t.titleSmall)?.copyWith(color: color),
        ),
      ],
    );
  }
}

/// One line describing how a bill affects you.
String billSummary(SplitData d, SplitBill b) {
  final me = d.me.id;
  final mine = d.shareOf(b, me);
  final paid = mine?.paid ?? 0;
  final owed = mine?.owed ?? 0;
  final net = paid - owed;
  final payers = (d.shares[b.id] ?? const <SplitShare>[]).where((s) => s.paid > 0).toList();
  final payer = payers.length == 1 ? d.name(payers.first.personId) : '${payers.length} people';
  switch (b.kind) {
    case 'payment':
      final to = (d.shares[b.id] ?? const <SplitShare>[]).where((s) => s.owed > 0).firstOrNull;
      return '$payer paid ${to == null ? 'someone' : d.name(to.personId)}';
    case 'lend':
      final other = (d.shares[b.id] ?? const <SplitShare>[])
          .where((s) => s.personId != me)
          .firstOrNull;
      final name = other == null ? 'someone' : d.name(other.personId);
      return paid > 0 ? 'You gave $name' : '$name gave you';
    default:
      if (mine == null) return '$payer paid · you’re not involved';
      if (net > 0) return '$payer paid · you lent ${rupees(net, paiseDigits: false)}';
      if (net < 0) return '$payer paid · you borrowed ${rupees(-net, paiseDigits: false)}';
      return '$payer paid · you’re even';
  }
}

IconData billIcon(SplitBill b) => switch (b.kind) {
  'payment' => Icons.handshake_rounded,
  'lend' => Icons.swap_horiz_rounded,
  _ => categoryIcon(Category.fromId(b.category)),
};

Color billColor(SplitBill b) => switch (b.kind) {
  'payment' => const Color(0xFF1BAF7A),
  'lend' => const Color(0xFF8E5BD8),
  _ => categoryColor(Category.fromId(b.category)),
};

class BillTile extends ConsumerWidget {
  const BillTile(this.bill, {super.key, required this.data, this.onTap, this.showGroup = true});

  final SplitBill bill;
  final SplitData data;
  final VoidCallback? onTap;
  final bool showGroup;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final g = data.group(bill.groupId);
    final mine = data.shareOf(bill, data.me.id);
    final net = (mine?.paid ?? 0) - (mine?.owed ?? 0);
    final due = bill.dueAt;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
        child: Row(
          children: [
            SizedBox(
              width: 40,
              child: Column(
                children: [
                  Text(
                    DateFormat('MMM').format(DateTime.fromMillisecondsSinceEpoch(bill.at)),
                    style: t.labelSmall?.copyWith(color: c.muted),
                  ),
                  Text(
                    DateFormat('d').format(DateTime.fromMillisecondsSinceEpoch(bill.at)),
                    style: t.titleMedium,
                  ),
                ],
              ),
            ),
            Gaps.w8,
            IconBubble(billIcon(bill), color: billColor(bill), size: 38),
            Gaps.w12,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    bill.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.titleSmall,
                  ),
                  Gaps.h4,
                  Text(
                    [
                      billSummary(data, bill),
                      if (showGroup && g != null) g.name,
                      if (due != null && bill.kind == 'lend')
                        'due ${DateFormat('d MMM').format(DateTime.fromMillisecondsSinceEpoch(due))}',
                    ].join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: t.bodySmall?.copyWith(color: c.muted),
                  ),
                ],
              ),
            ),
            Gaps.w8,
            if (bill.kind == 'payment')
              MoneyText(bill.amount, paiseDigits: false, style: t.titleSmall)
            else if (net != 0)
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    net > 0 ? 'you get' : 'you owe',
                    style: t.labelSmall?.copyWith(color: net > 0 ? c.income : c.warn),
                  ),
                  MoneyText(
                    net.abs(),
                    paiseDigits: false,
                    style: t.titleSmall?.copyWith(color: net > 0 ? c.income : c.warn),
                  ),
                ],
              )
            else
              Text('—', style: t.titleSmall?.copyWith(color: c.muted)),
          ],
        ),
      ),
    );
  }
}

/// Add or edit a friend.
Future<int?> showPersonSheet(BuildContext context, WidgetRef ref, {Person? existing}) async {
  final name = TextEditingController(text: existing?.name ?? '');
  final phone = TextEditingController(text: existing?.phone ?? '');
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                existing == null ? 'Add friend' : 'Edit friend',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              Gaps.h16,
              TextField(
                controller: name,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  prefixIcon: Icon(Icons.person_rounded),
                ),
              ),
              Gaps.h12,
              TextField(
                controller: phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Phone (optional)',
                  prefixIcon: Icon(Icons.phone_rounded),
                ),
              ),
              Gaps.h16,
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
            ],
          ),
        ),
      ),
    ),
  );
  final n = name.text.trim();
  final ph = phone.text.trim();
  name.dispose();
  phone.dispose();
  if (ok != true || n.isEmpty) return null;
  return ref.read(splitRepoProvider).savePerson(id: existing?.id, name: n, phone: ph);
}

/// Bills in a panel, [pageSize] at a time, so long histories don't build
/// hundreds of rows at once.
class BillList extends StatefulWidget {
  const BillList({
    super.key,
    required this.bills,
    required this.data,
    required this.onTap,
    this.showGroup = true,
    this.pageSize = 30,
  });

  final List<SplitBill> bills;
  final SplitData data;
  final void Function(SplitBill) onTap;
  final bool showGroup;
  final int pageSize;

  @override
  State<BillList> createState() => _BillListState();
}

class _BillListState extends State<BillList> {
  late int _shown = widget.pageSize;

  @override
  Widget build(BuildContext context) {
    final all = widget.bills;
    final shown = all.length < _shown ? all.length : _shown;
    final left = all.length - shown;
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Column(
        children: [
          for (var i = 0; i < shown; i++)
            BillTile(
              all[i],
              key: ValueKey(all[i].id),
              data: widget.data,
              showGroup: widget.showGroup,
              onTap: () => widget.onTap(all[i]),
            ),
          if (left > 0)
            TextButton(
              onPressed: () => setState(() => _shown += widget.pageSize),
              child: Text(
                'Show ${left < widget.pageSize ? left : widget.pageSize} more · $left older',
              ),
            ),
        ],
      ),
    );
  }
}
