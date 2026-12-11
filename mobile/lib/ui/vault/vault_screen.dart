import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/card_secrets.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../chrome.dart';
import '../forms/holder_forms.dart';
import '../loans/loan_common.dart';
import '../loans/loan_detail.dart';
import '../lock.dart';
import '../shell.dart';
import '../widgets.dart';
import 'card_visual.dart';
import 'details.dart';
import 'paste_cards_screen.dart';
import 'restore_balances.dart';

/// Import card numbers + CVVs from a JSON file (Settings and Vault use it).
Future<void> importCardSecretsFromFile(BuildContext context, WidgetRef ref) async {
  final file = await FilePicker.pickFile(type: FileType.any);
  if (file == null) return;
  try {
    final text = utf8.decode(await file.readAsBytes());
    final n = await ref.read(backupProvider).importCardSecrets(text);
    if (context.mounted) {
      showSnack(
        context,
        'Saved number & CVV for $n card${n == 1 ? '' : 's'}. Delete the file now.',
      );
    }
  } on FormatException catch (e) {
    if (context.mounted) showSnack(context, e.message);
  }
}

/// The data store: every bank account, card and loan account with details.
class VaultScreen extends ConsumerStatefulWidget {
  const VaultScreen({super.key});

  @override
  ConsumerState<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends ConsumerState<VaultScreen> {
  static const _autoHide = Duration(minutes: 2);

  /// Loaded only after a successful fingerprint / PIN check.
  Map<int, CardSecret>? _secrets;
  Timer? _hideTimer;

  bool get _revealed => _secrets != null;

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }

  void _hide() {
    _hideTimer?.cancel();
    if (mounted && _revealed) setState(() => _secrets = null);
  }

  Future<void> _reveal() async {
    if (_revealed) return _hide();
    if (!await verifyUser(context, ref, 'Show account & card details', grace: Duration.zero)) {
      return;
    }
    final store = ref.read(cardSecretsProvider);
    final cards = ref.read(cardsProvider).value ?? const <CreditCard>[];
    final out = <int, CardSecret>{};
    for (final c in cards) {
      out[c.id] = await store.read(c.id);
    }
    if (!mounted) return;
    setState(() => _secrets = out);
    final missing = cards.where((c) => (out[c.id]?.number ?? '').isEmpty).length;
    if (missing > 0 && mounted) {
      showSnack(
        context,
        '$missing card${missing == 1 ? ' has' : 's have'} no number saved yet. '
        'Tap “Add card number & CVV” under the card.',
      );
    }
    _hideTimer?.cancel();
    _hideTimer = Timer(_autoHide, _hide);
  }

  /// Three fields: number, expiry, CVV. Saved to the keystore.
  Future<void> _addSecret(CreditCard card) async {
    final number = TextEditingController();
    final expiry = TextEditingController(text: card.expiry);
    final cvv = TextEditingController();
    String? error;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SafeArea(
          child: StatefulBuilder(
            builder: (ctx, set) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(card.name, style: Theme.of(ctx).textTheme.titleLarge),
                  Text('Card ending ${card.last4}', style: Theme.of(ctx).textTheme.bodySmall),
                  Gaps.h16,
                  TextField(
                    controller: number,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    maxLength: 19,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Full card number',
                      counterText: '',
                      prefixIcon: Icon(Icons.credit_card_rounded),
                    ),
                  ),
                  Gaps.h12,
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: expiry,
                          maxLength: 5,
                          keyboardType: TextInputType.datetime,
                          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9/]'))],
                          decoration: const InputDecoration(
                            labelText: 'Valid thru (MM/YY)',
                            counterText: '',
                          ),
                        ),
                      ),
                      Gaps.w12,
                      Expanded(
                        child: TextField(
                          controller: cvv,
                          maxLength: 4,
                          obscureText: true,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          decoration: const InputDecoration(labelText: 'CVV', counterText: ''),
                        ),
                      ),
                    ],
                  ),
                  if (error != null) ...[
                    Gaps.h8,
                    Text(error!, style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
                  ],
                  Gaps.h16,
                  FilledButton(
                    onPressed: () {
                      final n = number.text.trim();
                      final e = expiry.text.trim();
                      if (n.length < 15) {
                        return set(() => error = 'Enter the full 15–16 digit card number');
                      }
                      if (card.last4.isNotEmpty && !n.endsWith(card.last4)) {
                        return set(() => error = 'This number doesn’t end in ${card.last4}');
                      }
                      if (e.isNotEmpty && !RegExp(r'^(0[1-9]|1[0-2])/\d{2}$').hasMatch(e)) {
                        return set(() => error = 'Expiry must look like 09/33');
                      }
                      if (cvv.text.trim().length < 3) {
                        return set(() => error = 'Enter the 3 or 4 digit CVV');
                      }
                      Navigator.pop(ctx, true);
                    },
                    child: const Text('Save securely'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (saved == true) {
      await ref
          .read(cardSecretsProvider)
          .write(card.id, CardSecret(number: number.text.trim(), cvv: cvv.text.trim()));
      final e = expiry.text.trim();
      if (e.isNotEmpty && e != card.expiry) {
        await ref.read(ledgerProvider).setCardExpiry(card.id, e);
      }
      ref.invalidate(cardsWithNumberProvider);
      if (_revealed) {
        final s = await ref.read(cardSecretsProvider).read(card.id);
        if (mounted) setState(() => _secrets = {...?_secrets, card.id: s});
      }
      if (mounted) showSnack(context, 'Saved ${card.name}. Tap “Show all details” to see it.');
    }
    number.dispose();
    expiry.dispose();
    cvv.dispose();
  }

  void _push(Widget w) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => w));

  @override
  Widget build(BuildContext context) {
    // Hide again when you leave the Vault tab or the app is locked.
    ref.listen(tabProvider, (_, next) {
      if (next != 5) _hide();
    });
    ref.listen(lockControllerProvider, (_, locked) {
      if (locked) _hide();
    });
    final banks = ref.watch(banksProvider).value ?? const <Bank>[];
    final cards = ref.watch(cardsProvider).value ?? const <CreditCard>[];
    final loans = ref.watch(loansProvider).value ?? const <Loan>[];
    final totals = ref.watch(totalsProvider);
    final hidden = ref.watch(hideAmountsProvider);
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final cs = Theme.of(context).colorScheme;
    final secrets = _secrets;
    // Known without unlocking: only whether a number exists, never the number.
    final withNumber = ref.watch(cardsWithNumberProvider).value;
    final missing = withNumber == null
        ? const <CreditCard>[]
        : cards.where((x) => !withNumber.contains(x.id)).toList();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
          children: [
            ScreenHeader(
              accent: tabAccents[5],
              eyebrow: 'Accounts & cards',
              title: 'Vault',
              subtitle: 'Stored only on this phone',
            ),
            Gaps.h12,
            // The one switch that reveals everything.
            Material(
              color: _revealed ? c.income.withValues(alpha: 0.12) : cs.primaryContainer,
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: _reveal,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Icon(
                        _revealed ? Icons.lock_open_rounded : Icons.fingerprint_rounded,
                        size: 30,
                        color: _revealed ? c.income : cs.primary,
                      ),
                      Gaps.w12,
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _revealed ? 'Details visible' : 'Show all details',
                              style: t.titleSmall,
                            ),
                            Text(
                              _revealed
                                  ? 'Account no., card no., expiry & CVV · hides in 2 min. Tap to hide now.'
                                  : 'Verify with fingerprint / PIN to see account numbers, card numbers, expiry and CVV',
                              style: t.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (missing.isNotEmpty) ...[
              Gaps.h12,
              Panel(
                color: c.warn.withValues(alpha: 0.12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.info_rounded, color: c.warn),
                        Gaps.w8,
                        Expanded(
                          child: Text(
                            '${missing.length} card${missing.length == 1 ? ' has' : 's have'} no '
                            'number / CVV saved yet',
                            style: t.titleSmall,
                          ),
                        ),
                      ],
                    ),
                    Gaps.h8,
                    Text(
                      'Card number, expiry and CVV show here only after you add them once. Copy '
                      'your card list from your notes and paste it, or open a card and tap Edit. '
                      'They are kept in the phone’s secure keystore.',
                      style: t.bodySmall,
                    ),
                    Gaps.h8,
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                          onPressed: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute<int>(builder: (_) => const PasteCardsScreen()),
                            );
                            ref.invalidate(cardsWithNumberProvider);
                            if (_revealed) {
                              _hide();
                              await _reveal();
                            }
                          },
                          icon: const Icon(Icons.content_paste_rounded),
                          label: const Text('Paste card details'),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
                          onPressed: () async {
                            await importCardSecretsFromFile(context, ref);
                            ref.invalidate(cardsWithNumberProvider);
                          },
                          icon: const Icon(Icons.file_open_rounded),
                          label: const Text('From file'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            Gaps.h16,
            SectionTitle(
              'Bank accounts',
              trailing: totals == null
                  ? null
                  : MoneyText(totals.cash, paiseDigits: false, style: t.titleSmall),
            ),
            if (banks.isEmpty)
              Panel(
                child: EmptyHint(
                  icon: Icons.account_balance_rounded,
                  title: 'No bank accounts',
                  action: 'Add bank account',
                  onAction: () => _push(const BankFormScreen()),
                ),
              )
            else
              for (final b in banks)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _BankCard(
                    bank: b,
                    revealed: _revealed,
                    onTap: () => _push(BankDetailScreen(bankId: b.id)),
                  ),
                ),
            Wrap(
              spacing: 4,
              children: [
                TextButton.icon(
                  onPressed: () => _push(const BankFormScreen()),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add bank account'),
                ),
                if (banks.isNotEmpty)
                  TextButton.icon(
                    onPressed: () => restoreStartingBalances(context, ref),
                    icon: const Icon(Icons.restore_rounded),
                    label: const Text('Restore starting balances'),
                  ),
              ],
            ),
            Gaps.h8,
            SectionTitle(
              'Credit cards',
              trailing: totals == null || totals.cardLimit == 0 || hidden
                  ? null
                  : Text(
                      '${compactRupees(totals.cardDues)} due · ${compactRupees(totals.cardLimit)} limit',
                      style: t.bodySmall?.copyWith(color: c.muted),
                    ),
            ),
            if (cards.isEmpty)
              Panel(
                child: EmptyHint(
                  icon: Icons.credit_card_rounded,
                  title: 'No credit cards',
                  action: 'Add credit card',
                  onAction: () => _push(const CardFormScreen()),
                ),
              )
            else
              for (final card in cards)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      GestureDetector(
                        onTap: () => _push(CardDetailScreen(cardId: card.id)),
                        child: Hero(
                          tag: 'card-${card.id}',
                          child: CardVisual(
                            card: card,
                            secret: secrets?[card.id],
                            hideAmounts: hidden,
                            onCopy: secrets == null
                                ? null
                                : (v, label) => copyText(context, v, label),
                          ),
                        ),
                      ),
                      if (withNumber != null && !withNumber.contains(card.id))
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: FilledButton.tonalIcon(
                            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                            onPressed: () => _addSecret(card),
                            icon: const Icon(Icons.add_card_rounded),
                            label: const Text('Add card number & CVV'),
                          ),
                        ),
                    ],
                  ),
                ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _push(const CardFormScreen()),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add credit card'),
              ),
            ),
            if (loans.isNotEmpty) ...[
              Gaps.h8,
              const SectionTitle('Loan accounts'),
              Panel(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    for (final (i, l) in loans.indexed) ...[
                      if (i > 0) const Divider(indent: 72),
                      ListTile(
                        onTap: () => _push(LoanDetailScreen(loanId: l.id)),
                        leading: IconBubble(
                          LoanType.fromId(l.type).icon,
                          color: LoanType.fromId(l.type).color,
                        ),
                        title: Text(l.name, style: t.titleSmall),
                        subtitle: Text(
                          [
                            if (l.lender.isNotEmpty) l.lender,
                            if (l.accountNumber.isNotEmpty)
                              _revealed ? l.accountNumber : maskTail(l.accountNumber),
                          ].join(' · '),
                          style: t.bodySmall?.copyWith(color: c.muted),
                        ),
                        trailing: _revealed && l.accountNumber.isNotEmpty
                            ? IconButton(
                                tooltip: 'Copy',
                                onPressed: () =>
                                    copyText(context, l.accountNumber, 'Loan account number'),
                                icon: const Icon(Icons.copy_rounded),
                              )
                            : MoneyText(l.outstanding, paiseDigits: false, style: t.titleSmall),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _BankCard extends StatelessWidget {
  const _BankCard({required this.bank, required this.revealed, required this.onTap});

  final Bank bank;
  final bool revealed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final number = bank.accountNumber;
    final mono = t.titleMedium?.copyWith(
      letterSpacing: 1,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Panel(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              BankAvatar(bank.name),
              Gaps.w12,
              Expanded(child: Text(bank.name, style: t.titleSmall)),
              MoneyText(bank.balance, style: t.titleSmall),
              Gaps.w8,
            ],
          ),
          Gaps.h12,
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Account number', style: t.labelSmall?.copyWith(color: c.muted)),
                    Text(
                      number.isEmpty
                          ? 'Not saved'
                          : revealed
                          ? number
                          : maskTail(number),
                      style: mono,
                    ),
                    if (revealed && bank.ifsc != null) ...[
                      Gaps.h4,
                      Text('IFSC ${bank.ifsc}', style: t.bodySmall),
                    ],
                  ],
                ),
              ),
              if (revealed && number.isNotEmpty)
                IconButton(
                  tooltip: 'Copy account number',
                  onPressed: () => copyText(context, number, 'Account number'),
                  icon: const Icon(Icons.copy_rounded),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
