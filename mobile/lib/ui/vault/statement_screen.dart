import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/util/dates.dart';
import '../../data/database.dart';
import '../../data/ledger.dart';
import '../../data/providers.dart';
import '../widgets.dart';
import 'statement_import_screen.dart';

/// End of the last day of last month: where a monthly bank statement closes.
DateTime lastMonthEnd([DateTime? now]) {
  final last = YearMonth.of(now ?? DateTime.now()).previous.lastDay;
  return _endOf(last);
}

DateTime _endOf(DateTime d) => DateTime(d.year, d.month, d.day, 23, 59, 59, 999);

/// Sets a bank balance or card dues from a statement: type the closing
/// balance (or total due) and its date; everything recorded after that date
/// is added on top.
class StatementScreen extends ConsumerStatefulWidget {
  const StatementScreen({super.key, this.holder});

  final HolderRef? holder;

  @override
  ConsumerState<StatementScreen> createState() => _StatementScreenState();
}

class _StatementScreenState extends ConsumerState<StatementScreen> {
  HolderRef? _holder;
  DateTime _asOf = lastMonthEnd();
  final _amount = TextEditingController();
  StatementCheck? _check;
  int _token = 0;
  bool _saving = false;

  /// Statement SMS already offered for this card (so typing isn't overwritten).
  int? _offeredFor;

  @override
  void initState() {
    super.initState();
    _holder = widget.holder;
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  bool get _isCard => _holder?.type == Holder.card;

  Future<void> _refresh() async {
    final h = _holder;
    final v = parseAmount(_amount.text);
    final token = ++_token;
    if (h == null || v == null) {
      setState(() => _check = null);
      return;
    }
    final check = await ref.read(ledgerProvider).checkStatement(h, closing: v, asOf: _asOf);
    if (mounted && token == _token) setState(() => _check = check);
  }

  void _useSms(CardStatement s) {
    setState(() {
      _asOf = s.asOf;
      _amount.text = amountInput(s.due);
      _offeredFor = s.cardId;
    });
    _refresh();
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _asOf,
      firstDate: DateTime.now().subtract(const Duration(days: 400)),
      lastDate: DateTime.now(),
      helpText: _isCard ? 'Statement date' : 'Statement closing date',
    );
    if (d == null) return;
    setState(() => _asOf = _endOf(d));
    await _refresh();
  }

  Future<void> _save() async {
    final h = _holder;
    final v = parseAmount(_amount.text);
    if (h == null || v == null) return;
    setState(() => _saving = true);
    final check = await ref.read(ledgerProvider).applyStatement(h, closing: v, asOf: _asOf);
    if (!mounted) return;
    Navigator.pop(context);
    showSnack(
      context,
      '${_isCard ? 'Dues' : 'Balance'} set to ${rupees(check.newBalance)} from the statement',
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final banks = ref.watch(banksProvider).value ?? const <Bank>[];
    final cards = ref.watch(cardsProvider).value ?? const <CreditCard>[];
    final h = _holder;
    final sms = h?.type == Holder.card ? ref.watch(cardStatementProvider(h!.id)) : null;
    final mark = h == null ? null : ref.watch(lastStatementProvider(h));
    final date = DateFormat('d MMM yyyy').format(_asOf);

    // A card with a statement SMS starts from it.
    if (sms != null && _offeredFor != sms.cardId && _amount.text.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _offeredFor != sms.cardId) _useSms(sms);
      });
    }

    final items = <DropdownMenuItem<HolderRef>>[
      for (final b in banks)
        DropdownMenuItem(
          value: (type: Holder.bank, id: b.id),
          child: Row(
            children: [
              const Icon(Icons.account_balance_rounded, size: 18),
              Gaps.w8,
              Flexible(child: Text(b.name, overflow: TextOverflow.ellipsis)),
            ],
          ),
        ),
      for (final card in cards)
        DropdownMenuItem(
          value: (type: Holder.card, id: card.id),
          child: Row(
            children: [
              const Icon(Icons.credit_card_rounded, size: 18),
              Gaps.w8,
              Flexible(
                child: Text('${card.name} ••${card.last4}', overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
        ),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Update from statement')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        children: [
          Panel(
            color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Have the statement PDF?', style: t.titleSmall),
                Gaps.h4,
                Text(
                  'Hisab reads every transaction in it, adds the ones it missed, shows any it has '
                  'that the bank doesn’t, and sets the balance to match.',
                  style: t.bodySmall?.copyWith(color: c.muted),
                ),
                Gaps.h12,
                FilledButton.icon(
                  onPressed: () async {
                    await importStatementPdf(context, ref, holder: _holder);
                    if (mounted) await _refresh();
                  },
                  icon: const Icon(Icons.picture_as_pdf_rounded),
                  label: const Text('Import statement PDF'),
                ),
              ],
            ),
          ),
          Gaps.h16,
          Text(
            'Or type the figure from your last statement. Hisab sets the balance as it was on '
            'that date, then adds everything recorded after it, so nothing is counted twice.',
            style: t.bodyMedium?.copyWith(color: c.muted),
          ),
          Gaps.h16,
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<HolderRef>(
                  // Rebuilt once accounts load, so a preselected one shows.
                  key: ValueKey('${items.length}:${h?.type.id}:${h?.id}'),
                  initialValue: items.any((i) => i.value == h) ? h : null,
                  isExpanded: true,
                  items: items,
                  decoration: const InputDecoration(labelText: 'Account or card'),
                  onChanged: (v) {
                    setState(() {
                      _holder = v;
                      _offeredFor = null;
                      _amount.clear();
                      _asOf = lastMonthEnd();
                    });
                    _refresh();
                  },
                ),
                Gaps.h16,
                InkWell(
                  onTap: _pickDate,
                  borderRadius: BorderRadius.circular(12),
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: _isCard ? 'Statement date' : 'Statement closing date',
                      suffixIcon: const Icon(Icons.calendar_month_rounded),
                    ),
                    child: Text(date),
                  ),
                ),
                Gaps.h16,
                TextField(
                  controller: _amount,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: amountFormatters,
                  onChanged: (_) => _refresh(),
                  decoration: InputDecoration(
                    labelText: _isCard ? 'Total amount due' : 'Closing balance',
                    helperText: _isCard
                        ? 'The “total due” on the statement, not the minimum'
                        : 'The balance at the end of the statement',
                    prefixText: '₹ ',
                  ),
                ),
              ],
            ),
          ),
          if (sms != null) ...[
            Gaps.h12,
            Panel(
              color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
              child: Row(
                children: [
                  const Icon(Icons.sms_rounded),
                  Gaps.w12,
                  Expanded(
                    child: Text(
                      [
                        'Statement SMS of ${DateFormat('d MMM').format(sms.date)}: '
                            '${rupees(sms.due)} due',
                        if (sms.min != null) 'min ${rupees(sms.min!, paiseDigits: false)}',
                        if (sms.dueDate != null)
                          'pay by ${DateFormat('d MMM').format(sms.dueDate!)}',
                      ].join(' · '),
                      style: t.bodyMedium,
                    ),
                  ),
                  TextButton(onPressed: () => _useSms(sms), child: const Text('Use')),
                ],
              ),
            ),
          ],
          if (mark != null) ...[
            Gaps.h8,
            Text(
              'Last set from a statement of ${DateFormat('d MMM yyyy').format(mark.asOf)} '
              '(${rupees(mark.closing, paiseDigits: false)}).',
              style: t.bodySmall?.copyWith(color: c.muted),
            ),
          ],
          if (_check case final ch?) ...[
            Gaps.h16,
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Line(_isCard ? 'Due on $date' : 'Balance on $date', rupees(ch.closing)),
                  _Line(_isCard ? '+ Spent after it' : '+ Money in after it', rupees(ch.added)),
                  _Line(_isCard ? '− Paid after it' : '− Money out after it', rupees(ch.removed)),
                  const Divider(height: 20),
                  _Line(_isCard ? 'Dues now' : 'Balance now', rupees(ch.newBalance), bold: true),
                  Gaps.h8,
                  Text(
                    '${ch.entries} entr${ch.entries == 1 ? 'y' : 'ies'} after the statement. '
                    '${ch.difference == 0 ? 'Same as Hisab shows now.' : 'Hisab shows ${rupees(ch.current)} now (${rupees(ch.difference, plus: true)}).'}',
                    style: t.bodySmall?.copyWith(color: c.muted),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            onPressed: _check == null || _saving ? null : _save,
            icon: const Icon(Icons.check_rounded),
            label: Text(_isCard ? 'Update dues' : 'Update balance'),
          ),
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value, {this.bold = false});

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final style = bold ? t.titleMedium : t.bodyMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(value, style: style),
        ],
      ),
    );
  }
}
