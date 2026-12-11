import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/categories.dart';
import '../../data/database.dart';
import '../../data/ledger.dart';
import '../../data/loan_math.dart';
import '../../data/providers.dart';
import '../entry/entry_form.dart';
import '../widgets.dart';
import 'loan_common.dart';

class LoanFormScreen extends ConsumerStatefulWidget {
  const LoanFormScreen({
    super.key,
    this.existing,
    this.presetPrincipal,
    this.presetRateBps,
    this.presetMonths,
  });

  final Loan? existing;

  /// From the calculator's "Save as loan".
  final int? presetPrincipal;
  final int? presetRateBps;
  final int? presetMonths;

  @override
  ConsumerState<LoanFormScreen> createState() => _LoanFormState();
}

class _LoanFormState extends ConsumerState<LoanFormScreen> {
  late final Loan? _e = widget.existing;
  late final _name = TextEditingController(text: _e?.name ?? '');
  late final _lender = TextEditingController(text: _e?.lender ?? '');
  late final _account = TextEditingController(text: _e?.accountNumber ?? '');
  late final _principal = TextEditingController(
    text: amountInput(_e?.principal ?? widget.presetPrincipal ?? 0),
  );
  late final _outstanding = TextEditingController(
    text: _e == null ? '' : amountInput(_e.outstanding),
  );
  late final _rate = TextEditingController(
    text: (_e?.rateBps ?? widget.presetRateBps) == null
        ? ''
        : rateLabel(_e?.rateBps ?? widget.presetRateBps!).replaceAll('%', ''),
  );
  late final _tenure = TextEditingController(
    text: () {
      final m = _e?.tenureMonths ?? widget.presetMonths;
      if (m == null) return '';
      return m % 12 == 0 ? '${m ~/ 12}' : '$m';
    }(),
  );
  late bool _years = (_e?.tenureMonths ?? widget.presetMonths ?? 12) % 12 == 0;
  late final _emi = TextEditingController(text: _e == null ? '' : amountInput(_e.emi));
  late final _emiDay = TextEditingController(text: _e?.emiDay?.toString() ?? '');
  late LoanType _type = LoanType.fromId(_e?.type ?? 'personal');
  late DateTime _start = _e == null
      ? DateTime.now()
      : DateTime.fromMillisecondsSinceEpoch(_e.startDate);
  bool _emiTouched = false;
  HolderRef? _creditTo;

  @override
  void initState() {
    super.initState();
    _emiTouched = _e != null;
    if (_e == null) _recalc();
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _lender,
      _account,
      _principal,
      _outstanding,
      _rate,
      _tenure,
      _emi,
      _emiDay,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  int? get _months {
    final n = int.tryParse(_tenure.text.trim());
    if (n == null || n <= 0) return null;
    return _years ? n * 12 : n;
  }

  int get _calculatedEmi {
    final p = parseAmount(_principal.text) ?? 0;
    final r = parseRate(_rate.text) ?? 0;
    final m = _months ?? 0;
    return LoanMath.emi(p, r, m);
  }

  void _recalc() {
    if (_emiTouched) return setState(() {});
    final e = _calculatedEmi;
    _emi.text = e == 0 ? '' : amountInput(e);
    setState(() {});
  }

  Future<void> _save() async {
    final principal = parseAmount(_principal.text);
    final rate = parseRate(_rate.text);
    final months = _months;
    final emi = parseAmount(_emi.text);
    final outstanding = _outstanding.text.trim().isEmpty
        ? principal
        : parseAmount(_outstanding.text);
    final day = int.tryParse(_emiDay.text.trim());
    String? err;
    if (_name.text.trim().isEmpty) {
      err = 'Give the loan a name';
    } else if (principal == null || principal <= 0) {
      err = 'Enter the loan amount';
    } else if (rate == null) {
      err = 'Enter the interest rate, e.g. 10.5';
    } else if (months == null) {
      err = 'Enter the tenure';
    } else if (emi == null || emi <= 0) {
      err = 'Enter the EMI';
    } else if (outstanding == null || outstanding < 0) {
      err = 'Outstanding is not a valid amount';
    } else if (day != null && (day < 1 || day > 31)) {
      err = 'EMI day must be 1–31';
    }
    if (err != null) return showSnack(context, err);
    final ledger = ref.read(ledgerProvider);
    final id = await ledger.saveLoan(
      id: _e?.id,
      name: _name.text,
      lender: _lender.text,
      accountNumber: _account.text,
      type: _type.id,
      principal: principal!,
      outstanding: outstanding!,
      rateBps: rate!,
      tenureMonths: months!,
      emi: emi!,
      startDate: _start,
      emiDay: day,
      closed: outstanding <= 0,
    );
    final credit = _creditTo;
    if (_e == null && credit != null) {
      await ledger.addEntry(
        kind: EntryKind.income,
        amount: principal,
        to: credit,
        category: Category.loanTaken,
        merchant: _lender.text.isEmpty ? _name.text : _lender.text,
        note: 'Loan disbursed · ${_name.text.trim()}',
        at: _start,
      );
    }
    if (mounted) Navigator.pop(context, id);
  }

  Future<void> _delete() async {
    final e = _e!;
    final ok = await confirm(
      context,
      title: 'Delete ${e.name}?',
      message: 'Its payments stay in Activity.',
    );
    if (!ok) return;
    await ref.read(ledgerProvider).deleteHolder(Holder.loan, e.id);
    if (mounted) {
      Navigator.of(context)
        ..pop()
        ..pop();
    }
  }

  Widget _field(
    TextEditingController c,
    String label, {
    IconData? icon,
    bool money = false,
    bool digits = false,
    bool decimal = false,
    String? helper,
    String? suffix,
    ValueChanged<String>? onChanged,
    TextCapitalization caps = TextCapitalization.none,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: c,
      textCapitalization: caps,
      keyboardType: money || decimal
          ? const TextInputType.numberWithOptions(decimal: true)
          : digits
          ? TextInputType.number
          : TextInputType.text,
      inputFormatters: money
          ? amountFormatters
          : decimal
          ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))]
          : digits
          ? [FilteringTextInputFormatter.digitsOnly]
          : null,
      decoration: InputDecoration(
        labelText: label,
        helperText: helper,
        helperMaxLines: 2,
        prefixIcon: icon == null ? null : Icon(icon),
        prefixText: money ? '₹ ' : null,
        suffixText: suffix,
      ),
      onChanged: onChanged,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final calc = _calculatedEmi;
    final typed = parseAmount(_emi.text);
    return Scaffold(
      appBar: AppBar(
        title: Text(_e == null ? 'Add loan' : 'Edit loan'),
        actions: [
          if (_e != null)
            IconButton(
              tooltip: 'Delete',
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline_rounded),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final lt in LoanType.values)
                ChoiceChip(
                  avatar: Icon(lt.icon, size: 18, color: lt.color),
                  label: Text(lt.label),
                  selected: _type == lt,
                  onSelected: (_) => setState(() => _type = lt),
                ),
            ],
          ),
          Gaps.h16,
          _field(
            _name,
            'Loan name',
            icon: Icons.label_rounded,
            caps: TextCapitalization.words,
            helper: 'e.g. Home loan, Bike loan',
          ),
          _field(
            _lender,
            'Lender (bank / NBFC)',
            icon: Icons.account_balance_rounded,
            caps: TextCapitalization.words,
          ),
          _field(_account, 'Loan account number', icon: Icons.numbers_rounded),
          _field(
            _principal,
            'Loan amount',
            icon: Icons.payments_rounded,
            money: true,
            onChanged: (_) => _recalc(),
          ),
          _field(
            _rate,
            'Interest rate (per year)',
            icon: Icons.percent_rounded,
            decimal: true,
            suffix: '%',
            onChanged: (_) => _recalc(),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _field(
                  _tenure,
                  'Tenure',
                  icon: Icons.timelapse_rounded,
                  digits: true,
                  onChanged: (_) => _recalc(),
                ),
              ),
              Gaps.w12,
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: true, label: Text('Years')),
                    ButtonSegment(value: false, label: Text('Months')),
                  ],
                  selected: {_years},
                  onSelectionChanged: (s) {
                    _years = s.first;
                    _recalc();
                  },
                ),
              ),
            ],
          ),
          _field(
            _emi,
            'Monthly EMI',
            icon: Icons.event_repeat_rounded,
            money: true,
            onChanged: (_) => setState(() => _emiTouched = true),
            helper: calc > 0 && typed != calc
                ? 'Calculated EMI: ${rupees(calc)} (tap ↺ to use it)'
                : 'Calculated from amount, rate and tenure',
          ),
          if (calc > 0 && typed != calc)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () {
                  _emiTouched = false;
                  _recalc();
                },
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Use calculated EMI'),
              ),
            ),
          _field(
            _outstanding,
            'Outstanding now (optional)',
            icon: Icons.account_balance_wallet_rounded,
            money: true,
            helper:
                'Leave empty for a new loan. If you have paid EMIs already, enter what you '
                'still owe.',
          ),
          _field(
            _emiDay,
            'EMI day of month (optional)',
            icon: Icons.event_rounded,
            digits: true,
            helper: 'Used for “EMI due” reminders',
          ),
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            onTap: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: _start,
                firstDate: DateTime(2000),
                lastDate: DateTime.now().add(const Duration(days: 365)),
              );
              if (d != null) setState(() => _start = d);
            },
            child: Row(
              children: [
                const Icon(Icons.flag_rounded),
                Gaps.w12,
                Expanded(child: Text('Started ${DateFormat('d MMM yyyy').format(_start)}')),
                Text(
                  'Change',
                  style: t.labelLarge?.copyWith(color: Theme.of(context).colorScheme.primary),
                ),
              ],
            ),
          ),
          if (_e == null) ...[
            Gaps.h16,
            Text(
              'Loan amount credited to (optional)',
              style: t.labelLarge?.copyWith(color: c.muted),
            ),
            Gaps.h8,
            HolderPicker(
              types: const {Holder.bank},
              selected: _creditTo,
              allowNone: true,
              noneLabel: 'Don’t add to a bank',
              onChanged: (h) => setState(() => _creditTo = h),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(onPressed: _save, child: const Text('Save loan')),
        ),
      ),
    );
  }
}
