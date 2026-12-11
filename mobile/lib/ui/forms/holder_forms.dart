import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/util/dates.dart';
import '../../data/card_secrets.dart';
import '../../data/database.dart';
import '../../data/ledger.dart';
import '../../data/providers.dart';
import '../entry/entry_form.dart';
import '../vault/paste_cards_screen.dart';
import '../widgets.dart';

/// Shared scaffold for the add/edit forms.
class _FormPage extends StatelessWidget {
  const _FormPage({
    required this.title,
    required this.children,
    required this.onSave,
    this.onDelete,
  });

  final String title;
  final List<Widget> children;
  final VoidCallback onSave;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          if (onDelete != null)
            IconButton(
              tooltip: 'Delete',
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline_rounded),
            ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 40), children: children),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(onPressed: onSave, child: const Text('Save')),
        ),
      ),
    );
  }
}

Widget _field(
  TextEditingController c,
  String label, {
  IconData? icon,
  bool money = false,
  bool digits = false,
  String? hint,
  String? helper,
  int? maxLength,
  bool obscure = false,
  TextCapitalization caps = TextCapitalization.none,
  List<TextInputFormatter>? formatters,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: TextField(
    controller: c,
    obscureText: obscure,
    maxLength: maxLength,
    textCapitalization: caps,
    keyboardType: money
        ? const TextInputType.numberWithOptions(decimal: true)
        : digits
        ? TextInputType.number
        : TextInputType.text,
    inputFormatters:
        formatters ??
        (money
            ? amountFormatters
            : digits
            ? [FilteringTextInputFormatter.digitsOnly]
            : null),
    decoration: InputDecoration(
      labelText: label,
      hintText: hint,
      helperText: helper,
      prefixIcon: icon == null ? null : Icon(icon),
      prefixText: money ? '₹ ' : null,
      counterText: '',
    ),
  ),
);

Future<void> _deleteHolder(
  BuildContext context,
  WidgetRef ref,
  Holder type,
  int id,
  String name,
) async {
  final ok = await confirm(
    context,
    title: 'Delete $name?',
    message: 'Its past entries stay in Activity.',
  );
  if (!ok || !context.mounted) return;
  await ref.read(ledgerProvider).deleteHolder(type, id);
  if (type == Holder.card) await ref.read(cardSecretsProvider).delete(id);
  if (context.mounted) Navigator.pop(context);
}

// ------------------------------------------------------------------ bank

class BankFormScreen extends ConsumerStatefulWidget {
  const BankFormScreen({super.key, this.existing});

  final Bank? existing;

  @override
  ConsumerState<BankFormScreen> createState() => _BankFormState();
}

class _BankFormState extends ConsumerState<BankFormScreen> {
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _number = TextEditingController(text: widget.existing?.accountNumber ?? '');
  late final _ifsc = TextEditingController(text: widget.existing?.ifsc ?? '');
  late final _balance = TextEditingController(
    text: widget.existing == null ? '' : Money0.input(widget.existing!.balance),
  );

  @override
  void dispose() {
    for (final c in [_name, _number, _ifsc, _balance]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final balance = _balance.text.trim().isEmpty ? 0 : parseAmount(_balance.text);
    if (_name.text.trim().isEmpty || balance == null) {
      showSnack(context, 'Enter a bank name and a valid balance');
      return;
    }
    final e = widget.existing;
    await ref
        .read(ledgerProvider)
        .saveBank(
          id: e?.id,
          name: _name.text,
          accountNumber: _number.text,
          ifsc: _ifsc.text.toUpperCase(),
          balance: balance,
          balanceChanged: e == null || e.balance != balance,
        );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.existing;
    return _FormPage(
      title: e == null ? 'Add bank account' : 'Edit bank account',
      onSave: _save,
      onDelete: e == null ? null : () => _deleteHolder(context, ref, Holder.bank, e.id, e.name),
      children: [
        _field(
          _name,
          'Bank name',
          icon: Icons.account_balance_rounded,
          caps: TextCapitalization.words,
        ),
        _field(_number, 'Account number', icon: Icons.numbers_rounded, digits: true),
        _field(
          _ifsc,
          'IFSC (optional)',
          icon: Icons.qr_code_rounded,
          caps: TextCapitalization.characters,
        ),
        _field(
          _balance,
          'Current balance',
          icon: Icons.account_balance_wallet_rounded,
          money: true,
          helper: 'Bank SMS after this moment update it automatically',
        ),
      ],
    );
  }
}

/// Small helper so forms show "7221.26" rather than "".
abstract final class Money0 {
  static String input(int paise) => paise == 0 ? '0' : amountInput(paise);
}

// ------------------------------------------------------------------ card

class CardFormScreen extends ConsumerStatefulWidget {
  const CardFormScreen({super.key, this.existing, this.secret});

  final CreditCard? existing;
  final CardSecret? secret;

  @override
  ConsumerState<CardFormScreen> createState() => _CardFormState();
}

class _CardFormState extends ConsumerState<CardFormScreen> {
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _issuer = TextEditingController(text: widget.existing?.issuer ?? '');
  late final _number = TextEditingController(text: widget.secret?.number ?? '');
  late final _last4 = TextEditingController(text: widget.existing?.last4 ?? '');
  late final _cvv = TextEditingController(text: widget.secret?.cvv ?? '');
  late final _expiry = TextEditingController(text: widget.existing?.expiry ?? '');
  late final _limit = TextEditingController(
    text: widget.existing == null ? '' : Money0.input(widget.existing!.creditLimit),
  );
  late final _spent = TextEditingController(
    text: widget.existing == null ? '' : Money0.input(widget.existing!.spent),
  );
  late final _due = TextEditingController(text: widget.existing?.dueDay?.toString() ?? '');

  @override
  void dispose() {
    for (final c in [_name, _issuer, _number, _last4, _cvv, _expiry, _limit, _spent, _due]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final number = _number.text.replaceAll(RegExp(r'\D'), '');
    final last4 = number.length >= 4 ? number.substring(number.length - 4) : _last4.text.trim();
    final limit = _limit.text.trim().isEmpty ? 0 : parseAmount(_limit.text);
    final spent = _spent.text.trim().isEmpty ? 0 : parseAmount(_spent.text);
    final due = int.tryParse(_due.text.trim());
    if (_name.text.trim().isEmpty || limit == null || spent == null) {
      showSnack(context, 'Enter a card name and valid amounts');
      return;
    }
    if (due != null && (due < 1 || due > 31)) {
      showSnack(context, 'Due day must be 1–31');
      return;
    }
    if (_expiry.text.trim().isNotEmpty &&
        !RegExp(r'^(0[1-9]|1[0-2])/\d{2}$').hasMatch(_expiry.text.trim())) {
      showSnack(context, 'Expiry must look like 09/33');
      return;
    }
    final e = widget.existing;
    final id = await ref
        .read(ledgerProvider)
        .saveCard(
          id: e?.id,
          name: _name.text,
          issuer: _issuer.text,
          network: number.isNotEmpty ? detectNetwork(number) : (e?.network ?? 'other'),
          last4: last4,
          creditLimit: limit,
          spent: spent,
          expiry: _expiry.text,
          dueDay: due,
          spentChanged: e == null || e.spent != spent,
        );
    await ref
        .read(cardSecretsProvider)
        .write(id, CardSecret(number: number, cvv: _cvv.text.trim()));
    ref.invalidate(cardsWithNumberProvider);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.existing;
    final c = HisabColors.of(context);
    return _FormPage(
      title: e == null ? 'Add credit card' : 'Edit credit card',
      onSave: _save,
      onDelete: e == null ? null : () => _deleteHolder(context, ref, Holder.card, e.id, e.name),
      children: [
        _field(
          _name,
          'Card name',
          icon: Icons.credit_card_rounded,
          hint: 'e.g. Axis Neo',
          caps: TextCapitalization.words,
        ),
        _field(
          _issuer,
          'Issuing bank',
          icon: Icons.account_balance_rounded,
          caps: TextCapitalization.words,
        ),
        _field(_limit, 'Credit limit', icon: Icons.speed_rounded, money: true),
        _field(
          _spent,
          'Current spends (outstanding)',
          icon: Icons.shopping_cart_rounded,
          money: true,
          helper: 'Card SMS after this moment update it automatically',
        ),
        _field(
          _due,
          'Bill due day of month (optional)',
          icon: Icons.event_rounded,
          digits: true,
          maxLength: 2,
        ),
        Gaps.h8,
        Row(
          children: [
            Icon(Icons.lock_rounded, size: 16, color: c.muted),
            Gaps.w8,
            Expanded(
              child: Text(
                'Stored in the phone’s secure keystore, never in backups unless you choose.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.muted),
              ),
            ),
          ],
        ),
        Gaps.h12,
        _field(_number, 'Full card number', icon: Icons.pin_rounded, digits: true, maxLength: 19),
        if (_number.text.isEmpty)
          _field(_last4, 'Last 4 digits', icon: Icons.tag_rounded, digits: true, maxLength: 4),
        Row(
          children: [
            Expanded(
              child: _field(
                _expiry,
                'Valid thru',
                icon: Icons.calendar_month_rounded,
                hint: 'MM/YY',
                maxLength: 5,
                formatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9/]'))],
              ),
            ),
            Gaps.w12,
            Expanded(
              child: _field(
                _cvv,
                'CVV',
                icon: Icons.password_rounded,
                digits: true,
                maxLength: 4,
                obscure: true,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------ fund

class FundFormScreen extends ConsumerStatefulWidget {
  const FundFormScreen({super.key, this.existing});

  final Fund? existing;

  @override
  ConsumerState<FundFormScreen> createState() => _FundFormState();
}

class _FundFormState extends ConsumerState<FundFormScreen> {
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _invested = TextEditingController(
    text: widget.existing == null ? '' : Money0.input(widget.existing!.invested),
  );
  late final _current = TextEditingController(
    text: widget.existing?.currentValue == null ? '' : amountInput(widget.existing!.currentValue!),
  );
  late final _sip = TextEditingController(
    text: widget.existing == null ? '' : amountInput(widget.existing!.sip),
  );
  late final _sipDay = TextEditingController(text: widget.existing?.sipDay?.toString() ?? '');

  @override
  void dispose() {
    for (final c in [_name, _invested, _current, _sip, _sipDay]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (await _persist() && mounted) Navigator.pop(context);
  }

  /// Validates and saves the form. False (with a message) if invalid.
  Future<bool> _persist() async {
    final invested = _invested.text.trim().isEmpty ? 0 : parseAmount(_invested.text);
    final current = _current.text.trim().isEmpty ? null : parseAmount(_current.text);
    final sip = _sip.text.trim().isEmpty ? 0 : parseAmount(_sip.text);
    final day = int.tryParse(_sipDay.text.trim());
    if (_name.text.trim().isEmpty || invested == null || sip == null) {
      showSnack(context, 'Enter a name and valid amounts');
      return false;
    }
    if (_current.text.trim().isNotEmpty && current == null) {
      showSnack(context, 'Current value is not a valid amount');
      return false;
    }
    if (day != null && (day < 1 || day > 31)) {
      showSnack(context, 'SIP day must be 1–31');
      return false;
    }
    await ref
        .read(ledgerProvider)
        .saveFund(
          id: widget.existing?.id,
          name: _name.text,
          invested: invested,
          currentValue: current,
          sip: sip,
          sipDay: day,
        );
    return true;
  }

  Future<void> _markSip(Fund f) async {
    // Keep what you typed (e.g. the SIP day) before adding the instalment.
    if (!await _persist() || !mounted) return;
    HolderRef? from;
    final picked = await showModalBottomSheet<({HolderRef? from})>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Add ${rupees(f.sip, paiseDigits: false)} SIP',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              Gaps.h8,
              const Text(
                'Also deduct it from a bank? Skip if the bank SMS already recorded the debit.',
              ),
              Gaps.h12,
              StatefulBuilder(
                builder: (ctx, set) => HolderPicker(
                  types: const {Holder.bank},
                  selected: from,
                  allowNone: true,
                  noneLabel: 'Don’t deduct',
                  onChanged: (h) => set(() => from = h),
                ),
              ),
              Gaps.h16,
              FilledButton(
                onPressed: () => Navigator.pop(ctx, (from: from)),
                child: const Text('Add SIP'),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked == null) return;
    await ref.read(ledgerProvider).markSipPaid(f, fromBank: picked.from);
    if (mounted) {
      showSnack(context, 'SIP added to ${f.name}');
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.existing;
    final paid = e?.lastSipMonth == YearMonth.now().toApi();
    return _FormPage(
      title: e == null ? 'Add mutual fund' : 'Edit mutual fund',
      onSave: _save,
      onDelete: e == null ? null : () => _deleteHolder(context, ref, Holder.fund, e.id, e.name),
      children: [
        _field(_name, 'Fund name', icon: Icons.pie_chart_rounded, caps: TextCapitalization.words),
        _field(_invested, 'Total invested', icon: Icons.savings_rounded, money: true),
        _field(
          _current,
          'Current value (optional)',
          icon: Icons.insights_rounded,
          money: true,
          helper: 'Leave empty to count the invested amount',
        ),
        _field(_sip, 'Monthly SIP', icon: Icons.autorenew_rounded, money: true),
        _field(
          _sipDay,
          'SIP day of month (optional)',
          icon: Icons.event_repeat_rounded,
          digits: true,
          maxLength: 2,
          helper: 'When set, the SIP is added to “invested” automatically every month',
        ),
        if (e != null && e.sip > 0) ...[
          Gaps.h8,
          OutlinedButton.icon(
            onPressed: paid ? null : () => _markSip(e),
            icon: Icon(paid ? Icons.check_circle_rounded : Icons.add_task_rounded),
            label: Text(paid ? 'This month’s SIP is added' : 'Add this month’s SIP now'),
          ),
        ],
      ],
    );
  }
}

// ------------------------------------------------------------------ stock

class StockFormScreen extends ConsumerStatefulWidget {
  const StockFormScreen({super.key, this.existing});

  final Stock? existing;

  @override
  ConsumerState<StockFormScreen> createState() => _StockFormState();
}

class _StockFormState extends ConsumerState<StockFormScreen> {
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _invested = TextEditingController(
    text: widget.existing == null ? '' : Money0.input(widget.existing!.invested),
  );
  late final _current = TextEditingController(
    text: widget.existing?.currentValue == null ? '' : amountInput(widget.existing!.currentValue!),
  );
  late final _qty = TextEditingController(text: widget.existing?.quantity?.toString() ?? '');

  @override
  void dispose() {
    for (final c in [_name, _invested, _current, _qty]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final invested = _invested.text.trim().isEmpty ? 0 : parseAmount(_invested.text);
    final current = _current.text.trim().isEmpty ? null : parseAmount(_current.text);
    if (_name.text.trim().isEmpty || invested == null) {
      showSnack(context, 'Enter a name and a valid amount');
      return;
    }
    if (_current.text.trim().isNotEmpty && current == null) {
      showSnack(context, 'Current value is not a valid amount');
      return;
    }
    await ref
        .read(ledgerProvider)
        .saveStock(
          id: widget.existing?.id,
          name: _name.text,
          invested: invested,
          currentValue: current,
          quantity: int.tryParse(_qty.text.trim()),
        );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.existing;
    return _FormPage(
      title: e == null ? 'Add stock' : 'Edit stock',
      onSave: _save,
      onDelete: e == null ? null : () => _deleteHolder(context, ref, Holder.stock, e.id, e.name),
      children: [
        _field(
          _name,
          'Stock / ETF name',
          icon: Icons.show_chart_rounded,
          caps: TextCapitalization.words,
        ),
        _field(_invested, 'Invested', icon: Icons.savings_rounded, money: true),
        _field(
          _current,
          'Current value (optional)',
          icon: Icons.insights_rounded,
          money: true,
          helper: 'Leave empty to count the invested amount',
        ),
        _field(_qty, 'Quantity (optional)', icon: Icons.tag_rounded, digits: true),
      ],
    );
  }
}
