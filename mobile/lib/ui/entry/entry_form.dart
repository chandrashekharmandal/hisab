import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/categories.dart';
import '../../data/database.dart';
import '../../data/ledger.dart';
import '../../data/loan_math.dart';
import '../../data/providers.dart';
import '../widgets.dart';

/// Add or edit a spend, money-in, card bill, transfer or investment.
class EntryFormScreen extends ConsumerStatefulWidget {
  const EntryFormScreen({super.key, this.kind = EntryKind.spend, this.existing, this.preset});

  final EntryKind kind;
  final Entry? existing;

  /// Pre-selects an account (e.g. "Pay bill" from a card).
  final HolderRef? preset;

  @override
  ConsumerState<EntryFormScreen> createState() => _EntryFormScreenState();
}

class _EntryFormScreenState extends ConsumerState<EntryFormScreen> {
  late EntryKind _kind;
  late final TextEditingController _amount;
  late final TextEditingController _merchant;
  late final TextEditingController _note;
  late final TextEditingController _interest;
  bool _interestTouched = false;
  HolderRef? _from;
  HolderRef? _to;
  Category? _category;
  late DateTime _at;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _kind = e == null ? widget.kind : EntryKind.fromId(e.kind);
    _amount = TextEditingController(text: e == null ? '' : amountInput(e.amount));
    _merchant = TextEditingController(text: e?.merchant ?? '');
    _note = TextEditingController(text: e?.note ?? '');
    _interest = TextEditingController(text: e?.interest == null ? '' : amountInput(e!.interest!));
    _interestTouched = e?.interest != null;
    _at = e == null ? DateTime.now() : entryTime(e);
    if (e != null) {
      _from = _ref(e.fromType, e.fromId);
      _to = _ref(e.toType, e.toId);
      _category = Category.fromId(e.category);
    } else if (widget.preset != null) {
      final p = widget.preset!;
      if (_kind == EntryKind.spend || (_kind == EntryKind.transfer && p.type == Holder.bank)) {
        _from = p;
      } else {
        _to = p;
      }
    }
  }

  static HolderRef? _ref(String? type, int? id) {
    final h = Holder.fromId(type);
    return h == null || id == null ? null : (type: h, id: id);
  }

  @override
  void dispose() {
    _amount.dispose();
    _merchant.dispose();
    _note.dispose();
    _interest.dispose();
    super.dispose();
  }

  void _setKind(EntryKind k) {
    setState(() {
      _kind = k;
      _error = null;
      _category = null;
      final from = _from;
      final to = _to;
      _from = from != null && _fromTypes.contains(from.type) ? from : null;
      _to = to != null && _toTypes.contains(to.type) ? to : null;
    });
  }

  Set<Holder> get _fromTypes => switch (_kind) {
    EntryKind.spend => {Holder.bank, Holder.card},
    EntryKind.income => {},
    EntryKind.cardBill ||
    EntryKind.transfer ||
    EntryKind.invest ||
    EntryKind.loanEmi => {Holder.bank},
  };

  Set<Holder> get _toTypes => switch (_kind) {
    EntryKind.spend => {},
    EntryKind.income => {Holder.bank, Holder.card},
    EntryKind.cardBill => {Holder.card},
    EntryKind.transfer => {Holder.bank},
    EntryKind.invest => {Holder.fund, Holder.stock},
    EntryKind.loanEmi => {Holder.loan},
  };

  bool get _fromRequired => _kind == EntryKind.spend || _kind == EntryKind.transfer;
  bool get _toRequired => _kind != EntryKind.spend;

  Category get _effectiveCategory => switch (_kind) {
    EntryKind.cardBill => Category.cardBill,
    EntryKind.transfer => Category.transfer,
    EntryKind.invest => Category.investment,
    EntryKind.loanEmi => Category.emi,
    EntryKind.spend => _category ?? guessCategory(_merchant.text),
    EntryKind.income => _category ?? guessCategory(_merchant.text, credit: true),
  };

  Future<void> _save() async {
    final amount = parseAmount(_amount.text);
    String? err;
    if (amount == null || amount <= 0) {
      err = 'Enter an amount';
    } else if (_fromRequired && _from == null) {
      err = _kind == EntryKind.spend ? 'Pick the bank or card you paid with' : 'Pick the bank';
    } else if (_toRequired && _to == null) {
      err = switch (_kind) {
        EntryKind.income => 'Pick where the money came in',
        EntryKind.cardBill => 'Pick the card you paid',
        EntryKind.invest => 'Pick the fund or stock',
        EntryKind.loanEmi => 'Pick the loan',
        _ => 'Pick the destination',
      };
    } else if (_from != null && _from == _to) {
      err = 'From and to must be different';
    }
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    final ledger = ref.read(ledgerProvider);
    final from = _fromTypes.isEmpty ? null : _from;
    final to = _toTypes.isEmpty ? null : _to;
    if (widget.existing == null && !await _confirmNotDuplicate(ledger, amount!, from, to)) return;
    setState(() => _saving = true);
    final interest = _kind == EntryKind.loanEmi ? (parseAmount(_interest.text) ?? 0) : null;
    final e = widget.existing;
    if (e == null) {
      await ledger.addEntry(
        kind: _kind,
        amount: amount!,
        from: from,
        to: to,
        category: _effectiveCategory,
        merchant: _merchant.text,
        note: _note.text,
        at: _at,
        interest: interest,
      );
    } else {
      await ledger.updateEntry(
        e,
        kind: _kind,
        amount: amount!,
        from: from,
        to: to,
        category: _effectiveCategory,
        merchant: _merchant.text,
        note: _note.text,
        at: _at,
        interest: interest,
      );
    }
    if (mounted) Navigator.pop(context, true);
  }

  /// Warns when the same amount is already recorded around this time
  /// (usually captured from an SMS or notification). True to go ahead.
  Future<bool> _confirmNotDuplicate(
    Ledger ledger,
    int amount,
    HolderRef? from,
    HolderRef? to,
  ) async {
    final debit = _kind != EntryKind.income;
    final twin = await ledger.findSimilar(
      amount: amount,
      debit: debit,
      at: _at,
      holder: debit ? from : to,
    );
    if (twin == null || !mounted) return true;
    final how = switch (twin.source) {
      'sms' => 'from a bank SMS',
      'notif' => 'from an app notification',
      'wa' => 'from WhatsApp',
      'sip' => 'as a SIP',
      _ => 'by you',
    };
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Already recorded?'),
        content: Text(
          '${rupees(twin.amount)} · ${entryTitle(twin)} · '
          '${DateFormat('d MMM, h:mm a').format(entryTime(twin))} was recorded $how. '
          'Saving this too would count it twice.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Don’t save')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save anyway')),
        ],
      ),
    );
    return ok ?? false;
  }

  /// Picking a loan pre-fills its EMI and this month's interest.
  void _pickTo(HolderRef? h) {
    setState(() => _to = h);
    if (_kind != EntryKind.loanEmi || h == null || h.type != Holder.loan) return;
    final loans = ref.read(loansProvider).value ?? const <Loan>[];
    final loan = loans.where((l) => l.id == h.id).firstOrNull;
    if (loan == null) return;
    if (_amount.text.trim().isEmpty) _amount.text = amountInput(loan.emi);
    if (!_interestTouched) {
      _interest.text = amountInput(LoanMath.monthlyInterest(loan.outstanding, loan.rateBps));
    }
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _at,
      firstDate: DateTime(2015),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (d == null || !mounted) return;
    final tm = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_at));
    setState(() {
      _at = DateTime(d.year, d.month, d.day, tm?.hour ?? _at.hour, tm?.minute ?? _at.minute);
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final cs = Theme.of(context).colorScheme;
    final accent = switch (_kind) {
      EntryKind.spend => c.expense,
      EntryKind.income => c.income,
      EntryKind.invest => c.funds,
      EntryKind.loanEmi => categoryColor(Category.loanTaken),
      _ => cs.primary,
    };
    final cats = switch (_kind) {
      EntryKind.spend => Category.spendCategories,
      EntryKind.income => Category.incomeCategories,
      _ => const <Category>[],
    };

    return Scaffold(
      appBar: AppBar(title: Text(widget.existing == null ? 'New entry' : 'Edit entry')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final k in EntryKind.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(_kindLabel(k)),
                      avatar: Icon(_kindIcon(k), size: 18),
                      selected: _kind == k,
                      onSelected: (_) => _setKind(k),
                    ),
                  ),
              ],
            ),
          ),
          Gaps.h24,
          Center(
            child: IntrinsicWidth(
              child: TextField(
                controller: _amount,
                autofocus: widget.existing == null,
                textAlign: TextAlign.center,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: amountFormatters,
                style: t.displaySmall?.copyWith(color: accent),
                decoration: InputDecoration(
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  prefixText: '₹ ',
                  prefixStyle: t.displaySmall?.copyWith(color: accent),
                  hintText: '0',
                  constraints: const BoxConstraints(minWidth: 120),
                ),
                onChanged: (_) => setState(() => _error = null),
              ),
            ),
          ),
          Gaps.h16,
          if (_fromTypes.isNotEmpty) ...[
            _Label(_kind == EntryKind.spend ? 'Paid with' : 'From bank'),
            HolderPicker(
              types: _fromTypes,
              selected: _from,
              allowNone: !_fromRequired,
              noneLabel: 'Not from my banks',
              onChanged: (h) => setState(() => _from = h),
            ),
            Gaps.h16,
          ],
          if (_toTypes.isNotEmpty) ...[
            _Label(switch (_kind) {
              EntryKind.income => 'Added to',
              EntryKind.cardBill => 'Card paid',
              EntryKind.invest => 'Invested in',
              EntryKind.loanEmi => 'Loan',
              _ => 'To',
            }),
            HolderPicker(types: _toTypes, selected: _to, onChanged: _pickTo),
            Gaps.h16,
          ],
          if (_kind == EntryKind.loanEmi) ...[
            TextField(
              controller: _interest,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: amountFormatters,
              decoration: const InputDecoration(
                labelText: 'Interest part',
                prefixText: '₹ ',
                prefixIcon: Icon(Icons.percent_rounded),
                helperText: 'Only the rest reduces the loan. 0 for a prepayment.',
              ),
              onChanged: (_) => _interestTouched = true,
            ),
            Gaps.h16,
          ],
          if (cats.isNotEmpty) ...[
            const _Label('Category'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final cat in cats)
                  ChoiceChip(
                    avatar: Icon(categoryIcon(cat), size: 18, color: categoryColor(cat)),
                    label: Text(cat.label),
                    selected: _effectiveCategory == cat,
                    onSelected: (_) => setState(() => _category = cat),
                  ),
              ],
            ),
            Gaps.h16,
          ],
          TextField(
            controller: _merchant,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: _kind == EntryKind.income ? 'From (payer)' : 'Where / to whom',
              prefixIcon: const Icon(Icons.storefront_rounded),
            ),
            onChanged: (_) => setState(() {}),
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
          Gaps.h12,
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            onTap: _pickDate,
            child: Row(
              children: [
                const Icon(Icons.event_rounded),
                Gaps.w12,
                Expanded(child: Text(DateFormat('EEE, d MMM yyyy · h:mm a').format(_at))),
                Text('Change', style: t.labelLarge?.copyWith(color: cs.primary)),
              ],
            ),
          ),
          if (_error != null) ...[
            Gaps.h16,
            Text(_error!, style: t.bodyMedium?.copyWith(color: cs.error)),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            style: FilledButton.styleFrom(backgroundColor: accent),
            onPressed: _saving ? null : _save,
            child: Text(widget.existing == null ? 'Save' : 'Save changes'),
          ),
        ),
      ),
    );
  }
}

String _kindLabel(EntryKind k) => switch (k) {
  EntryKind.spend => 'Spend',
  EntryKind.income => 'Add money',
  EntryKind.cardBill => 'Card bill',
  EntryKind.transfer => 'Transfer',
  EntryKind.invest => 'Invest',
  EntryKind.loanEmi => 'Loan EMI',
};

IconData _kindIcon(EntryKind k) => kindIcon(k);

IconData kindIcon(EntryKind k) => switch (k) {
  EntryKind.spend => Icons.north_east_rounded,
  EntryKind.income => Icons.south_west_rounded,
  EntryKind.cardBill => Icons.credit_score_rounded,
  EntryKind.transfer => Icons.swap_horiz_rounded,
  EntryKind.invest => Icons.trending_up_rounded,
  EntryKind.loanEmi => Icons.request_quote_rounded,
};

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8, left: 2),
    child: Text(
      text,
      style: Theme.of(context).textTheme.labelLarge?.copyWith(color: HisabColors.of(context).muted),
    ),
  );
}

/// Horizontal chips of banks / cards / funds / stocks.
class HolderPicker extends ConsumerWidget {
  const HolderPicker({
    super.key,
    required this.types,
    required this.selected,
    required this.onChanged,
    this.allowNone = false,
    this.noneLabel = 'None',
  });

  final Set<Holder> types;
  final HolderRef? selected;
  final ValueChanged<HolderRef?> onChanged;
  final bool allowNone;
  final String noneLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final options = <({HolderRef ref, String label, String sub, Widget leading})>[];
    if (types.contains(Holder.bank)) {
      for (final b in ref.watch(banksProvider).value ?? const <Bank>[]) {
        options.add((
          ref: (type: Holder.bank, id: b.id),
          label: b.name,
          sub: rupees(b.balance, paiseDigits: false),
          leading: BankAvatar(b.name, size: 28),
        ));
      }
    }
    if (types.contains(Holder.card)) {
      for (final c in ref.watch(cardsProvider).value ?? const <CreditCard>[]) {
        options.add((
          ref: (type: Holder.card, id: c.id),
          label: c.name,
          sub: '•• ${c.last4}',
          leading: BankAvatar(c.issuer.isEmpty ? c.name : c.issuer, size: 28),
        ));
      }
    }
    if (types.contains(Holder.fund)) {
      for (final f in ref.watch(fundsProvider).value ?? const <Fund>[]) {
        options.add((
          ref: (type: Holder.fund, id: f.id),
          label: f.name,
          sub: 'Mutual fund',
          leading: Icon(Icons.pie_chart_rounded, color: HisabColors.of(context).funds),
        ));
      }
    }
    if (types.contains(Holder.stock)) {
      for (final s in ref.watch(stocksProvider).value ?? const <Stock>[]) {
        options.add((
          ref: (type: Holder.stock, id: s.id),
          label: s.name,
          sub: 'Stock',
          leading: Icon(Icons.show_chart_rounded, color: HisabColors.of(context).stocks),
        ));
      }
    }
    if (types.contains(Holder.loan)) {
      for (final l in ref.watch(loansProvider).value ?? const <Loan>[]) {
        if (l.closed) continue;
        options.add((
          ref: (type: Holder.loan, id: l.id),
          label: l.name,
          sub: 'EMI ${rupees(l.emi, paiseDigits: false)}',
          leading: Icon(Icons.request_quote_rounded, color: categoryColor(Category.loanTaken)),
        ));
      }
    }
    if (options.isEmpty) {
      return Text(
        'Add one in the ${types.contains(Holder.loan)
            ? 'Loans'
            : types.contains(Holder.fund)
            ? 'Wealth'
            : 'Vault'} tab first.',
        style: TextStyle(color: HisabColors.of(context).muted),
      );
    }
    final cs = Theme.of(context).colorScheme;
    final border = HisabColors.of(context).border;
    Widget tile({
      required bool on,
      required VoidCallback onTap,
      required Widget leading,
      required String label,
      String? sub,
    }) => Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: on ? cs.primaryContainer : cs.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: on ? cs.primary : border, width: on ? 1.6 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 200),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                leading,
                Gaps.w8,
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      if (sub != null)
                        Text(sub, maxLines: 1, style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          if (allowNone)
            tile(
              on: selected == null,
              onTap: () => onChanged(null),
              leading: const Icon(Icons.block_rounded, size: 22),
              label: noneLabel,
            ),
          for (final o in options)
            tile(
              on: selected == o.ref,
              onTap: () => onChanged(o.ref),
              leading: o.leading,
              label: o.label,
              sub: ref.watch(hideAmountsProvider) && o.ref.type == Holder.bank ? null : o.sub,
            ),
        ],
      ),
    );
  }
}
