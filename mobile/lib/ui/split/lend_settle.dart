import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/categories.dart';
import '../../data/database.dart';
import '../../data/ledger.dart';
import '../../data/providers.dart';
import '../../data/split_math.dart';
import '../../data/split_repo.dart';
import '../entry/entry_form.dart';
import '../widgets.dart';
import 'split_common.dart';

/// "I gave ₹500 to Rahul" / "I took ₹2,000 from Priya".
class LendFormScreen extends ConsumerStatefulWidget {
  const LendFormScreen({super.key, this.personId, this.existing, this.gave = true});

  final int? personId;
  final SplitBill? existing;
  final bool gave;

  @override
  ConsumerState<LendFormScreen> createState() => _LendFormState();
}

class _LendFormState extends ConsumerState<LendFormScreen> {
  final _amount = TextEditingController();
  final _title = TextEditingController();
  final _note = TextEditingController();
  late bool _gave = widget.gave;
  int? _person;
  DateTime _at = DateTime.now();
  DateTime? _due;
  HolderRef? _account;
  bool _loaded = false;

  @override
  void dispose() {
    _amount.dispose();
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  void _init(SplitData d) {
    if (_loaded) return;
    _loaded = true;
    _person = widget.personId;
    final e = widget.existing;
    if (e == null) return;
    _amount.text = amountInput(e.amount);
    _title.text = e.title;
    _note.text = e.note ?? '';
    _at = DateTime.fromMillisecondsSinceEpoch(e.at);
    _due = e.dueAt == null ? null : DateTime.fromMillisecondsSinceEpoch(e.dueAt!);
    final mine = d.shareOf(e, d.me.id);
    _gave = (mine?.paid ?? 0) > 0;
    _person = (d.shares[e.id] ?? const <SplitShare>[])
        .where((s) => s.personId != d.me.id)
        .firstOrNull
        ?.personId;
  }

  Future<void> _save(SplitData d) async {
    final amount = parseAmount(_amount.text) ?? 0;
    final p = _person;
    if (p == null) return showSnack(context, 'Pick the person');
    if (amount <= 0) return showSnack(context, 'Enter the amount');
    final me = d.me.id;
    final title = _title.text.trim().isNotEmpty
        ? _title.text.trim()
        : (_gave ? 'Lent to ${d.name(p)}' : 'Borrowed from ${d.name(p)}');
    await ref
        .read(splitRepoProvider)
        .saveBill(
          existing: widget.existing,
          kind: 'lend',
          title: title,
          amount: amount,
          category: _gave ? Category.lent : Category.borrowed,
          method: SplitMethod.exact,
          at: _at,
          note: _note.text,
          dueAt: _due,
          rows: _gave
              ? [ShareRow(me, paid: amount), ShareRow(p, owed: amount)]
              : [ShareRow(p, paid: amount), ShareRow(me, owed: amount)],
          account: _account,
        );
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final d = ref.watch(splitProvider).value;
    if (d == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    _init(d);
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(widget.existing == null ? 'Lend / borrow' : 'Edit')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
        children: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(
                value: true,
                icon: Icon(Icons.call_made_rounded),
                label: Text('I gave money'),
              ),
              ButtonSegment(
                value: false,
                icon: Icon(Icons.call_received_rounded),
                label: Text('I took money'),
              ),
            ],
            selected: {_gave},
            onSelectionChanged: (s) => setState(() => _gave = s.first),
          ),
          Gaps.h16,
          Text(_gave ? 'Given to' : 'Taken from', style: t.labelLarge?.copyWith(color: c.muted)),
          Gaps.h8,
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in d.friends)
                ChoiceChip(
                  avatar: PersonAvatar(name: f.name, id: f.id, size: 22),
                  label: Text(f.name),
                  selected: _person == f.id,
                  onSelected: (_) => setState(() => _person = f.id),
                ),
              ActionChip(
                avatar: const Icon(Icons.person_add_rounded, size: 18),
                label: const Text('New person'),
                onPressed: () async {
                  final id = await showPersonSheet(context, ref);
                  if (id != null) setState(() => _person = id);
                },
              ),
            ],
          ),
          Gaps.h16,
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: amountFormatters,
            style: t.headlineMedium?.copyWith(color: _gave ? c.income : c.warn),
            decoration: const InputDecoration(labelText: 'Amount', prefixText: '₹ '),
          ),
          Gaps.h12,
          TextField(
            controller: _title,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'For (optional)',
              hintText: 'e.g. Rent advance, emergency',
              prefixIcon: Icon(Icons.label_rounded),
            ),
          ),
          Gaps.h12,
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            onTap: () async {
              final x = await showDatePicker(
                context: context,
                initialDate: _at,
                firstDate: DateTime(2015),
                lastDate: DateTime.now().add(const Duration(days: 1)),
              );
              if (x != null) setState(() => _at = x);
            },
            child: Row(
              children: [
                const Icon(Icons.event_rounded),
                Gaps.w12,
                Expanded(child: Text('On ${DateFormat('d MMM yyyy').format(_at)}')),
                Text('Change', style: t.labelLarge?.copyWith(color: cs.primary)),
              ],
            ),
          ),
          Gaps.h12,
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            onTap: () async {
              final x = await showDatePicker(
                context: context,
                initialDate: _due ?? DateTime.now().add(const Duration(days: 30)),
                firstDate: DateTime(2015),
                lastDate: DateTime(2100),
              );
              if (x != null) setState(() => _due = x);
            },
            child: Row(
              children: [
                const Icon(Icons.alarm_rounded),
                Gaps.w12,
                Expanded(
                  child: Text(
                    _due == null
                        ? 'Return by (optional)'
                        : 'Return by ${DateFormat('d MMM yyyy').format(_due!)}',
                  ),
                ),
                if (_due != null)
                  IconButton(
                    onPressed: () => setState(() => _due = null),
                    icon: const Icon(Icons.close_rounded),
                  ),
              ],
            ),
          ),
          Gaps.h12,
          TextField(
            controller: _note,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Note (optional)',
              prefixIcon: Icon(Icons.notes_rounded),
            ),
          ),
          Gaps.h16,
          Text(
            _gave ? 'Money went out of' : 'Money came into',
            style: t.labelLarge?.copyWith(color: c.muted),
          ),
          Gaps.h8,
          HolderPicker(
            types: const {Holder.bank},
            selected: _account,
            allowNone: true,
            noneLabel: 'Don’t record (cash / SMS has it)',
            onChanged: (h) => setState(() => _account = h),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(onPressed: () => _save(d), child: const Text('Save')),
        ),
      ),
    );
  }
}

/// Record a payment between two people ("Rahul paid you ₹500").
Future<void> showSettleUpSheet(
  BuildContext context,
  WidgetRef ref, {
  required int from,
  required int to,
  required int amount,
  int? groupId,
}) async {
  final d = ref.read(splitProvider).value;
  if (d == null) return;
  final amountCtl = TextEditingController(text: amountInput(amount));
  HolderRef? account;
  var payer = from;
  var payee = to;
  final involvesMe = from == d.me.id || to == d.me.id;
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: StatefulBuilder(
            builder: (ctx, set) {
              final t = Theme.of(ctx).textTheme;
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Settle up', style: t.titleLarge),
                  Gaps.h16,
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Column(
                        children: [
                          PersonAvatar(name: d.name(payer), id: payer, size: 52),
                          Gaps.h4,
                          Text(d.name(payer)),
                        ],
                      ),
                      IconButton(
                        tooltip: 'Swap',
                        onPressed: () => set(() {
                          final x = payer;
                          payer = payee;
                          payee = x;
                        }),
                        icon: const Icon(Icons.arrow_forward_rounded, size: 32),
                      ),
                      Column(
                        children: [
                          PersonAvatar(name: d.name(payee), id: payee, size: 52),
                          Gaps.h4,
                          Text(d.name(payee)),
                        ],
                      ),
                    ],
                  ),
                  Gaps.h8,
                  Text(
                    '${d.name(payer)} paid ${d.name(payee)}',
                    textAlign: TextAlign.center,
                    style: t.bodyMedium,
                  ),
                  Gaps.h12,
                  TextField(
                    controller: amountCtl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: amountFormatters,
                    textAlign: TextAlign.center,
                    style: t.headlineMedium,
                    decoration: const InputDecoration(prefixText: '₹ '),
                  ),
                  if (involvesMe) ...[
                    Gaps.h16,
                    Text(payer == d.me.id ? 'Paid from' : 'Received in', style: t.labelLarge),
                    Gaps.h8,
                    HolderPicker(
                      types: const {Holder.bank},
                      selected: account,
                      allowNone: true,
                      noneLabel: 'Don’t record (cash / SMS has it)',
                      onChanged: (h) => set(() => account = h),
                    ),
                  ],
                  Gaps.h16,
                  FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Record payment'),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
  final paid = parseAmount(amountCtl.text) ?? 0;
  amountCtl.dispose();
  if (ok != true || paid <= 0) return;
  await ref
      .read(splitRepoProvider)
      .saveBill(
        groupId: groupId,
        kind: 'payment',
        title: '${d.name(payer)} paid ${d.name(payee)}',
        amount: paid,
        category: Category.settle,
        method: SplitMethod.exact,
        at: DateTime.now(),
        rows: [
          ShareRow(payer, paid: paid),
          ShareRow(payee, owed: paid),
        ],
        account: account,
      );
  if (context.mounted) showSnack(context, 'Payment recorded');
}
