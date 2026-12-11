import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/card_secrets.dart';
import '../../data/database.dart';
import '../../data/ledger.dart';
import '../../data/providers.dart';
import '../activity/entry_sheet.dart';
import '../entry/entry_form.dart';
import '../forms/holder_forms.dart';
import '../lock.dart';
import '../widgets.dart';
import 'card_visual.dart';
import 'paste_cards_screen.dart';
import 'restore_balances.dart';
import 'statement_screen.dart';

const _revealGrace = Duration(minutes: 2);

/// Rows of label · value with optional reveal and copy.
class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    this.copyValue,
    this.onReveal,
    this.revealed = true,
  });

  final String label;
  final String value;
  final String? copyValue;
  final VoidCallback? onReveal;
  final bool revealed;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: t.labelMedium?.copyWith(color: c.muted)),
                Gaps.h4,
                SelectableText(
                  value,
                  style: t.titleMedium?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
          if (onReveal != null)
            IconButton(
              tooltip: revealed ? 'Hide' : 'Show',
              onPressed: onReveal,
              icon: Icon(revealed ? Icons.visibility_off_rounded : Icons.visibility_rounded),
            ),
          if (copyValue != null && revealed)
            IconButton(
              tooltip: 'Copy',
              onPressed: () => copyText(context, copyValue!, label),
              icon: const Icon(Icons.copy_rounded),
            ),
        ],
      ),
    );
  }
}

class _History extends ConsumerWidget {
  const _History(this.holder);

  final HolderRef holder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(holderEntriesProvider(holder)).value ?? const <Entry>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('History'),
        if (entries.isEmpty)
          const Panel(
            child: EmptyHint(icon: Icons.history_rounded, title: 'No entries yet'),
          )
        else
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(
              children: [
                for (final e in entries.take(50))
                  EntryTile(e, showDate: true, onTap: () => showEntrySheet(context, e)),
              ],
            ),
          ),
      ],
    );
  }
}

// ------------------------------------------------------------------ bank

class BankDetailScreen extends ConsumerStatefulWidget {
  const BankDetailScreen({super.key, required this.bankId});

  final int bankId;

  @override
  ConsumerState<BankDetailScreen> createState() => _BankDetailState();
}

class _BankDetailState extends ConsumerState<BankDetailScreen> {
  bool _reveal = false;

  Future<void> _toggle() async {
    if (_reveal) return setState(() => _reveal = false);
    final ok = await verifyUser(context, ref, 'Show account number', grace: _revealGrace);
    if (ok && mounted) setState(() => _reveal = true);
  }

  @override
  Widget build(BuildContext context) {
    final banks = ref.watch(banksProvider).value ?? const <Bank>[];
    final b = banks.where((x) => x.id == widget.bankId).firstOrNull;
    if (b == null) return const MissingPage(message: 'This account was deleted.');
    final c = HisabColors.of(context);
    final t = Theme.of(context).textTheme;
    final brand = bankBrand(b.name);
    void go(Widget w) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => w));
    final ref0 = (type: Holder.bank, id: b.id);
    return Scaffold(
      appBar: AppBar(
        title: Text(b.name),
        actions: [
          IconButton(
            tooltip: 'Edit',
            onPressed: () => go(BankFormScreen(existing: b)),
            icon: const Icon(Icons.edit_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [brand.color, Color.lerp(brand.color, Colors.black, 0.4)!],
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
                    BankAvatar(b.name, size: 36),
                    Gaps.w12,
                    Expanded(
                      child: Text(
                        'Available balance',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.8)),
                      ),
                    ),
                  ],
                ),
                Gaps.h12,
                HeroAmount(b.balance, color: Colors.white, size: 34),
              ],
            ),
          ),
          Gaps.h12,
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () => go(EntryFormScreen(kind: EntryKind.spend, preset: ref0)),
                  icon: const Icon(Icons.north_east_rounded),
                  label: const Text('Spend'),
                ),
              ),
              Gaps.w12,
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () => go(EntryFormScreen(kind: EntryKind.income, preset: ref0)),
                  icon: const Icon(Icons.south_west_rounded),
                  label: const Text('Add money'),
                ),
              ),
            ],
          ),
          Gaps.h8,
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => setExactBalance(context, ref, b),
                  icon: const Icon(Icons.tune_rounded),
                  label: const Text('Set exact'),
                ),
              ),
              Gaps.w12,
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => go(StatementScreen(holder: ref0)),
                  icon: const Icon(Icons.receipt_long_rounded),
                  label: const Text('From statement'),
                ),
              ),
            ],
          ),
          Gaps.h12,
          Panel(
            child: Column(
              children: [
                _DetailRow(
                  label: 'Account number',
                  value: b.accountNumber.isEmpty
                      ? '—'
                      : _reveal
                      ? b.accountNumber
                      : maskTail(b.accountNumber),
                  copyValue: b.accountNumber.isEmpty ? null : b.accountNumber,
                  revealed: _reveal,
                  onReveal: b.accountNumber.isEmpty ? null : _toggle,
                ),
                if (b.ifsc != null) ...[
                  const Divider(),
                  _DetailRow(label: 'IFSC', value: b.ifsc!, copyValue: b.ifsc),
                ],
              ],
            ),
          ),
          Gaps.h8,
          Text(
            'Bank SMS received after you last set this balance update it automatically.',
            style: t.bodySmall?.copyWith(color: c.muted),
          ),
          Gaps.h8,
          _History(ref0),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ card

class CardDetailScreen extends ConsumerStatefulWidget {
  const CardDetailScreen({super.key, required this.cardId});

  final int cardId;

  @override
  ConsumerState<CardDetailScreen> createState() => _CardDetailState();
}

class _CardDetailState extends ConsumerState<CardDetailScreen> {
  CardSecret? _secret;

  Future<CardSecret?> _unlockSecret() async {
    final ok = await verifyUser(context, ref, 'Show card details', grace: _revealGrace);
    if (!ok) return null;
    return ref.read(cardSecretsProvider).read(widget.cardId);
  }

  Future<void> _toggle() async {
    if (_secret != null) return setState(() => _secret = null);
    final s = await _unlockSecret();
    if (s != null && mounted) {
      if (s.isEmpty) showSnack(context, 'No card number saved yet. Add it below.');
      setState(() => _secret = s);
    }
  }

  Future<void> _edit(CreditCard card) async {
    final s = _secret ?? await _unlockSecret();
    if (s == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CardFormScreen(existing: card, secret: s),
      ),
    );
    if (mounted) setState(() => _secret = null);
  }

  @override
  Widget build(BuildContext context) {
    final cards = ref.watch(cardsProvider).value ?? const <CreditCard>[];
    final card = cards.where((x) => x.id == widget.cardId).firstOrNull;
    if (card == null) return const MissingPage(message: 'This card was deleted.');
    final c = HisabColors.of(context);
    final t = Theme.of(context).textTheme;
    final hidden = ref.watch(hideAmountsProvider);
    final s = _secret;
    final number = s?.number;
    final avail = card.creditLimit - card.spent;
    final ref0 = (type: Holder.card, id: card.id);
    void go(Widget w) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => w));

    return Scaffold(
      appBar: AppBar(
        title: Text(card.name),
        actions: [
          IconButton(
            tooltip: 'Edit',
            onPressed: () => _edit(card),
            icon: const Icon(Icons.edit_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
        children: [
          Hero(
            tag: 'card-${card.id}',
            child: CardVisual(
              card: card,
              secret: s,
              hideAmounts: hidden,
              onCopy: s == null ? null : (v, label) => copyText(context, v, label),
            ),
          ),
          Gaps.h16,
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: _toggle,
                  icon: Icon(s == null ? Icons.fingerprint_rounded : Icons.visibility_off_rounded),
                  label: Text(s == null ? 'Show details' : 'Hide details'),
                ),
              ),
              Gaps.w12,
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => go(EntryFormScreen(kind: EntryKind.cardBill, preset: ref0)),
                  icon: const Icon(Icons.credit_score_rounded),
                  label: const Text('Pay bill'),
                ),
              ),
            ],
          ),
          Gaps.h12,
          Panel(
            child: Row(
              children: [
                Expanded(
                  child: _Mini(label: 'Spent', paise: card.spent, color: c.expense),
                ),
                Expanded(
                  child: _Mini(label: 'Available', paise: avail, color: c.income),
                ),
                Expanded(
                  child: _Mini(label: 'Limit', paise: card.creditLimit, color: c.muted),
                ),
              ],
            ),
          ),
          Gaps.h8,
          _StatementButton(
            card: card,
            onTap: () => go(StatementScreen(holder: ref0)),
          ),
          Gaps.h12,
          if (s != null && (number == null || number.isEmpty)) ...[
            Panel(
              color: c.warn.withValues(alpha: 0.12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Card number & CVV not saved yet', style: t.titleSmall),
                  Gaps.h8,
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          onPressed: () => _edit(card),
                          child: const Text('Type them'),
                        ),
                      ),
                      Gaps.w8,
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute<int>(builder: (_) => const PasteCardsScreen()),
                            );
                            if (mounted) {
                              final fresh = await ref.read(cardSecretsProvider).read(card.id);
                              setState(() => _secret = fresh);
                            }
                          },
                          child: const Text('Paste list'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Gaps.h12,
          ],
          if (s != null)
            Panel(
              child: Column(
                children: [
                  _DetailRow(
                    label: 'Card number',
                    value: number == null || number.isEmpty
                        ? 'Not saved'
                        : formatCardNumber(number),
                    copyValue: number == null || number.isEmpty ? null : number,
                  ),
                  const Divider(),
                  Row(
                    children: [
                      Expanded(
                        child: _DetailRow(
                          label: 'Valid thru',
                          value: card.expiry.isEmpty ? '—' : card.expiry,
                        ),
                      ),
                      Expanded(
                        child: _DetailRow(
                          label: 'CVV',
                          value: s.cvv ?? 'Not saved',
                          copyValue: s.cvv,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          if (card.dueDay != null) ...[
            Gaps.h12,
            Panel(
              child: Row(
                children: [
                  IconBubble(Icons.event_rounded, color: c.warn),
                  Gaps.w12,
                  Expanded(
                    child: Text(
                      'Bill ${nextDayLabel(card.dueDay!, DateTime.now(), verb: 'due')}',
                      style: t.titleSmall,
                    ),
                  ),
                ],
              ),
            ),
          ],
          Gaps.h8,
          _History(ref0),
        ],
      ),
    );
  }
}

class _Mini extends StatelessWidget {
  const _Mini({required this.label, required this.paise, required this.color});

  final String label;
  final int paise;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: t.labelMedium?.copyWith(color: color)),
        Gaps.h4,
        MoneyText(paise, paiseDigits: false, style: t.titleSmall),
      ],
    );
  }
}

/// "Update from statement", highlighted when a statement SMS newer than the
/// dues you last set has come in.
class _StatementButton extends ConsumerWidget {
  const _StatementButton({required this.card, required this.onTap});

  final CreditCard card;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sms = ref.watch(cardStatementProvider(card.id));
    final fresh = sms != null && sms.asOf.millisecondsSinceEpoch > card.spentAsOf;
    if (!fresh) {
      return OutlinedButton.icon(
        onPressed: onTap,
        icon: const Icon(Icons.receipt_long_rounded),
        label: const Text('Update from statement'),
      );
    }
    return FilledButton.tonalIcon(
      onPressed: onTap,
      icon: const Icon(Icons.mark_email_unread_rounded),
      label: Text('New statement: ${rupees(sms.due, paiseDigits: false)} due · Update'),
    );
  }
}
