import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/money/money.dart';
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

/// Add / edit a shared expense.
class BillFormScreen extends ConsumerStatefulWidget {
  const BillFormScreen({super.key, this.existing, this.groupId, this.friendId});

  final SplitBill? existing;
  final int? groupId;
  final int? friendId;

  @override
  ConsumerState<BillFormScreen> createState() => _BillFormState();
}

class _BillFormState extends ConsumerState<BillFormScreen> {
  final _title = TextEditingController();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  Category _category = Category.food;
  bool _categoryTouched = false;
  DateTime _at = DateTime.now();
  int? _groupId;
  final Set<int> _friends = {};
  SplitMethod _method = SplitMethod.equal;

  /// Single payer, or null when several people paid ([_paidBy]).
  int? _payer;
  final Map<int, TextEditingController> _paidBy = {};
  final Map<int, bool> _included = {};
  final Map<int, TextEditingController> _values = {};
  HolderRef? _account;
  bool _loaded = false;

  @override
  void dispose() {
    for (final c in [_title, _amount, _note, ..._paidBy.values, ..._values.values]) {
      c.dispose();
    }
    super.dispose();
  }

  void _init(SplitData d) {
    if (_loaded) return;
    _loaded = true;
    _payer = d.me.id;
    final e = widget.existing;
    if (e == null) {
      _groupId = widget.groupId;
      if (widget.friendId != null) _friends.add(widget.friendId!);
      return;
    }
    _title.text = e.title;
    _amount.text = amountInput(e.amount);
    _note.text = e.note ?? '';
    _category = Category.fromId(e.category);
    _categoryTouched = true;
    _at = DateTime.fromMillisecondsSinceEpoch(e.at);
    _groupId = e.groupId;
    _method = SplitMethod.fromId(e.method);
    final shares = d.shares[e.id] ?? const <SplitShare>[];
    if (_groupId == null) {
      _friends.addAll(shares.map((s) => s.personId).where((id) => id != d.me.id));
    }
    final payers = shares.where((s) => s.paid > 0).toList();
    if (payers.length == 1) {
      _payer = payers.single.personId;
    } else {
      _payer = null;
      for (final s in payers) {
        _paidBy[s.personId] = TextEditingController(text: amountInput(s.paid));
      }
    }
    for (final s in shares) {
      _included[s.personId] = s.owed > 0 || s.input != null;
      if (s.input != null) _values[s.personId] = TextEditingController(text: _fmtInput(s.input!));
    }
  }

  String _fmtInput(int v) => switch (_method) {
    SplitMethod.exact || SplitMethod.adjust => Money(v).toInputText(),
    SplitMethod.percent => Money(v).toInputText(),
    SplitMethod.shares => '$v',
    SplitMethod.equal => '',
  };

  List<int> _participants(SplitData d) {
    final ids = _groupId != null
        ? [
            ...(d.members[_groupId] ?? <int>[d.me.id]),
          ]
        : [d.me.id, ..._friends];
    return ids.toSet().toList();
  }

  TextEditingController _valueCtl(int id) => _values.putIfAbsent(id, TextEditingController.new);

  void _setMethod(SplitMethod m, List<int> people) {
    setState(() {
      _method = m;
      for (final c in _values.values) {
        c.text = '';
      }
      if (m == SplitMethod.percent && people.isNotEmpty) {
        final parts = apportion(10000, List.filled(people.length, 1));
        for (var i = 0; i < people.length; i++) {
          _valueCtl(people[i]).text = Money(parts[i]).toInputText();
        }
      } else if (m == SplitMethod.shares) {
        for (final p in people) {
          _valueCtl(p).text = '1';
        }
      }
    });
  }

  int? _parseValue(String text) {
    final s = text.trim();
    if (s.isEmpty) return null;
    if (_method == SplitMethod.shares) return int.tryParse(s);
    return Money.tryParse(s, allowGrouping: true)?.paise;
  }

  List<SplitInput> _inputs(List<int> people) => [
    for (final p in people)
      SplitInput(
        p,
        included: _method == SplitMethod.equal ? (_included[p] ?? true) : true,
        value: _method == SplitMethod.equal ? null : _parseValue(_values[p]?.text ?? ''),
      ),
  ];

  /// Who paid what, or an error.
  ({Map<int, int>? paid, String? error}) _paid(int total) {
    final payer = _payer;
    if (payer != null) return (paid: {payer: total}, error: null);
    final m = <int, int>{};
    for (final e in _paidBy.entries) {
      final v = parseAmount(e.value.text) ?? 0;
      if (v > 0) m[e.key] = v;
    }
    final sum = m.values.fold(0, (a, v) => a + v);
    if (sum != total) {
      return (paid: null, error: 'Payers add up to ${rupees(sum)}, not ${rupees(total)}');
    }
    return (paid: m, error: null);
  }

  Future<void> _save(SplitData d) async {
    final total = parseAmount(_amount.text) ?? 0;
    final people = _participants(d);
    String? err;
    if (_title.text.trim().isEmpty) err = 'Add a description';
    if (err == null && total <= 0) err = 'Enter the amount';
    if (err == null && people.length < 2) err = 'Add at least one friend or pick a group';
    final owed = computeOwed(_method, total, _inputs(people));
    err ??= owed.error;
    final paid = _paid(total);
    err ??= paid.error;
    if (err != null) return showSnack(context, err);
    final rows = <ShareRow>[];
    for (final p in {...people, ...paid.paid!.keys}) {
      final input = _method == SplitMethod.equal ? null : _parseValue(_values[p]?.text ?? '');
      rows.add(ShareRow(p, paid: paid.paid![p] ?? 0, owed: owed.owed![p] ?? 0, input: input));
    }
    await ref
        .read(splitRepoProvider)
        .saveBill(
          existing: widget.existing,
          groupId: _groupId,
          kind: 'expense',
          title: _title.text,
          amount: total,
          category: _category,
          method: _method,
          at: _at,
          note: _note.text,
          rows: rows,
          account: (paid.paid![d.me.id] ?? 0) > 0 ? _account : null,
        );
    if (mounted) Navigator.pop(context, true);
  }

  Future<void> _pickPayer(SplitData d, List<int> people) async {
    final picked = await showModalBottomSheet<int>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(title: Text('Who paid?')),
            for (final p in people)
              ListTile(
                leading: PersonAvatar(name: d.name(p), id: p, size: 34),
                title: Text(d.name(p)),
                trailing: _payer == p ? const Icon(Icons.check_rounded) : null,
                onTap: () => Navigator.pop(ctx, p),
              ),
            ListTile(
              leading: const Icon(Icons.groups_rounded),
              title: const Text('Multiple people'),
              trailing: _payer == null ? const Icon(Icons.check_rounded) : null,
              onTap: () => Navigator.pop(ctx, -1),
            ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    setState(() {
      if (picked == -1) {
        _payer = null;
        for (final p in people) {
          _paidBy.putIfAbsent(p, TextEditingController.new);
        }
      } else {
        _payer = picked;
      }
    });
  }

  Future<void> _pickCategory() async {
    final picked = await showModalBottomSheet<Category>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final cat in Category.spendCategories)
                ChoiceChip(
                  avatar: Icon(categoryIcon(cat), size: 18, color: categoryColor(cat)),
                  label: Text(cat.label),
                  selected: cat == _category,
                  onSelected: (_) => Navigator.pop(ctx, cat),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked != null) {
      setState(() {
        _category = picked;
        _categoryTouched = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(splitProvider).value;
    if (data == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    _init(data);
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final cs = Theme.of(context).colorScheme;
    final people = _participants(data);
    final total = parseAmount(_amount.text) ?? 0;
    final result = computeOwed(_method, total, _inputs(people));
    final paidResult = _paid(total);
    final iPaid = (paidResult.paid?[data.me.id] ?? 0) > 0;
    final groups = data.groups.where((g) => !g.archived).toList();

    return Scaffold(
      appBar: AppBar(title: Text(widget.existing == null ? 'Add expense' : 'Edit expense')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
        children: [
          // With whom
          Text('With', style: t.labelLarge?.copyWith(color: c.muted)),
          Gaps.h8,
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  avatar: const Icon(Icons.person_rounded, size: 18),
                  label: const Text('Friends (no group)'),
                  selected: _groupId == null,
                  onSelected: (_) => setState(() => _groupId = null),
                ),
                for (final g in groups) ...[
                  Gaps.w8,
                  ChoiceChip(
                    avatar: Icon(GroupKind.fromId(g.kind).icon, size: 18),
                    label: Text(g.name),
                    selected: _groupId == g.id,
                    onSelected: (_) => setState(() => _groupId = g.id),
                  ),
                ],
              ],
            ),
          ),
          if (_groupId == null) ...[
            Gaps.h8,
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in data.friends)
                  FilterChip(
                    avatar: PersonAvatar(name: f.name, id: f.id, size: 22),
                    label: Text(f.name),
                    selected: _friends.contains(f.id),
                    onSelected: (on) =>
                        setState(() => on ? _friends.add(f.id) : _friends.remove(f.id)),
                  ),
                ActionChip(
                  avatar: const Icon(Icons.person_add_rounded, size: 18),
                  label: const Text('New friend'),
                  onPressed: () async {
                    final id = await showPersonSheet(context, ref);
                    if (id != null) setState(() => _friends.add(id));
                  },
                ),
              ],
            ),
          ],
          Gaps.h16,
          Row(
            children: [
              InkWell(
                onTap: _pickCategory,
                borderRadius: BorderRadius.circular(14),
                child: IconBubble(
                  categoryIcon(_category),
                  color: categoryColor(_category),
                  size: 52,
                ),
              ),
              Gaps.w12,
              Expanded(
                child: TextField(
                  controller: _title,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Description'),
                  onChanged: (v) {
                    if (!_categoryTouched) setState(() => _category = guessCategory(v));
                  },
                ),
              ),
            ],
          ),
          Gaps.h12,
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: amountFormatters,
            style: t.headlineMedium,
            decoration: const InputDecoration(labelText: 'Amount', prefixText: '₹ '),
            onChanged: (_) => setState(() {}),
          ),
          Gaps.h16,
          // "Paid by X and split equally" like Splitwise.
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              const Text('Paid by'),
              ActionChip(
                label: Text(_payer == null ? 'multiple people' : data.name(_payer!)),
                onPressed: () => _pickPayer(data, people),
              ),
              const Text('and split'),
              PopupMenuButton<SplitMethod>(
                initialValue: _method,
                onSelected: (m) => _setMethod(m, people),
                itemBuilder: (_) => [
                  for (final m in SplitMethod.values)
                    PopupMenuItem(value: m, child: Text('${m.symbol}  ${m.label}')),
                ],
                child: Chip(
                  label: Text(_method.label.toLowerCase()),
                  avatar: const Icon(Icons.arrow_drop_down_rounded),
                ),
              ),
            ],
          ),
          if (_payer == null) ...[
            Gaps.h12,
            Panel(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Column(
                children: [
                  for (final p in people)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          PersonAvatar(name: data.name(p), id: p, size: 30),
                          Gaps.w12,
                          Expanded(child: Text('${data.name(p)} paid')),
                          SizedBox(
                            width: 120,
                            child: TextField(
                              controller: _paidBy.putIfAbsent(p, TextEditingController.new),
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              inputFormatters: amountFormatters,
                              textAlign: TextAlign.right,
                              decoration: const InputDecoration(isDense: true, prefixText: '₹ '),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (paidResult.error != null && total > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(paidResult.error!, style: TextStyle(color: cs.error)),
                    ),
                ],
              ),
            ),
          ],
          Gaps.h12,
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SegmentedButton<SplitMethod>(
              showSelectedIcon: false,
              segments: [
                for (final m in SplitMethod.values)
                  ButtonSegment(value: m, label: Text(m.symbol), tooltip: m.label),
              ],
              selected: {_method},
              onSelectionChanged: (s) => _setMethod(s.first, people),
            ),
          ),
          Gaps.h8,
          Panel(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: Column(
              children: [
                for (final p in people)
                  _ShareRow(
                    name: data.name(p),
                    id: p,
                    method: _method,
                    included: _included[p] ?? true,
                    onIncluded: (v) => setState(() => _included[p] = v),
                    controller: _valueCtl(p),
                    owed: result.owed?[p],
                    onChanged: () => setState(() {}),
                  ),
                const Divider(),
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    children: [
                      Icon(
                        result.error == null
                            ? Icons.check_circle_rounded
                            : Icons.error_outline_rounded,
                        size: 18,
                        color: result.error == null ? c.income : cs.error,
                      ),
                      Gaps.w8,
                      Expanded(
                        child: Text(
                          result.error ??
                              (total > 0
                                  ? 'Adds up to ${rupees(total)}'
                                  : 'Enter the amount to see each share'),
                          style: t.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Gaps.h16,
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            onTap: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: _at,
                firstDate: DateTime(2015),
                lastDate: DateTime.now().add(const Duration(days: 1)),
              );
              if (d != null) {
                setState(() => _at = DateTime(d.year, d.month, d.day, _at.hour, _at.minute));
              }
            },
            child: Row(
              children: [
                const Icon(Icons.event_rounded),
                Gaps.w12,
                Expanded(child: Text(DateFormat('EEE, d MMM yyyy').format(_at))),
                Text('Change', style: t.labelLarge?.copyWith(color: cs.primary)),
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
          if (iPaid) ...[
            Gaps.h16,
            Text('Also record in my accounts', style: t.labelLarge?.copyWith(color: c.muted)),
            Gaps.h8,
            HolderPicker(
              types: const {Holder.bank, Holder.card},
              selected: _account,
              allowNone: true,
              noneLabel: 'No (SMS records it)',
              onChanged: (h) => setState(() => _account = h),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(onPressed: () => _save(data), child: const Text('Save expense')),
        ),
      ),
    );
  }
}

class _ShareRow extends StatelessWidget {
  const _ShareRow({
    required this.name,
    required this.id,
    required this.method,
    required this.included,
    required this.onIncluded,
    required this.controller,
    required this.owed,
    required this.onChanged,
  });

  final String name;
  final int id;
  final SplitMethod method;
  final bool included;
  final ValueChanged<bool> onIncluded;
  final TextEditingController controller;
  final int? owed;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final share = Text(
      owed == null ? '' : rupees(owed!),
      style: t.bodySmall?.copyWith(color: c.muted),
    );
    Widget field(String? prefix, String? suffix, {bool signed = false, bool integer = false}) =>
        SizedBox(
          width: 104,
          child: TextField(
            controller: controller,
            textAlign: TextAlign.right,
            keyboardType: TextInputType.numberWithOptions(decimal: !integer, signed: signed),
            inputFormatters: [
              FilteringTextInputFormatter.allow(
                RegExp(signed ? r'[0-9.,-]' : (integer ? r'[0-9]' : r'[0-9.,]')),
              ),
            ],
            decoration: InputDecoration(isDense: true, prefixText: prefix, suffixText: suffix),
            onChanged: (_) => onChanged(),
          ),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          PersonAvatar(name: name, id: id, size: 32),
          Gaps.w12,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: t.bodyMedium),
                if (method != SplitMethod.exact) share,
              ],
            ),
          ),
          switch (method) {
            SplitMethod.equal => Checkbox(
              value: included,
              onChanged: (v) => onIncluded(v ?? false),
            ),
            SplitMethod.exact => field('₹ ', null),
            SplitMethod.percent => field(null, '%'),
            SplitMethod.shares => field(null, 'shares', integer: true),
            SplitMethod.adjust => field('± ₹', null, signed: true),
          },
        ],
      ),
    );
  }
}
