import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/card_paste.dart';
import '../../data/card_secrets.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../widgets.dart';

/// Which cards already have a number saved (no secret is read into the UI).
final cardsWithNumberProvider = FutureProvider<Set<int>>((ref) async {
  final cards = ref.watch(cardsProvider).value ?? const <CreditCard>[];
  final store = ref.watch(cardSecretsProvider);
  final out = <int>{};
  for (final c in cards) {
    if (((await store.read(c.id)).number ?? '').isNotEmpty) out.add(c.id);
  }
  return out;
});

/// Paste card rows (number, expiry, CVV) copied from your notes; each is
/// matched to a saved card by its last 4 digits and stored in the keystore.
class PasteCardsScreen extends ConsumerStatefulWidget {
  const PasteCardsScreen({super.key});

  @override
  ConsumerState<PasteCardsScreen> createState() => _PasteCardsScreenState();
}

class _PasteCardsScreenState extends ConsumerState<PasteCardsScreen> {
  final _text = TextEditingController();
  List<PastedCard> _found = const [];

  @override
  void dispose() {
    _text.clear();
    _text.dispose();
    super.dispose();
  }

  void _parse() =>
      setState(() => _found = parseCardText(_text.text, ref.read(cardsProvider).value ?? const []));

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    _text.text = data?.text ?? '';
    _parse();
  }

  Future<void> _save() async {
    final store = ref.read(cardSecretsProvider);
    final ledger = ref.read(ledgerProvider);
    var n = 0;
    for (final f in _found) {
      final card = f.card;
      if (card == null) continue;
      final old = await store.read(card.id);
      await store.write(card.id, CardSecret(number: f.number, cvv: f.cvv ?? old.cvv));
      if (f.expiry != null && f.expiry != card.expiry) {
        await ledger.setCardExpiry(card.id, f.expiry!);
      }
      n++;
    }
    // Don't leave card numbers on the clipboard.
    await Clipboard.setData(const ClipboardData(text: ''));
    ref.invalidate(cardsWithNumberProvider);
    if (!mounted) return;
    showSnack(context, 'Saved details for $n card${n == 1 ? '' : 's'}');
    Navigator.pop(context, n);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final matched = _found.where((f) => f.card != null).length;
    return Scaffold(
      appBar: AppBar(title: const Text('Paste card details')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
        children: [
          Text(
            'Copy your card list from your notes (one card per line, with number, expiry MM/YY '
            'and CVV) and paste it here. Each line is matched to your saved card by its last 4 '
            'digits. Other text on the line, like the limit, is ignored.',
            style: t.bodyMedium?.copyWith(color: c.muted),
          ),
          Gaps.h12,
          OutlinedButton.icon(
            onPressed: _pasteFromClipboard,
            icon: const Icon(Icons.content_paste_rounded),
            label: const Text('Paste from clipboard'),
          ),
          Gaps.h12,
          TextField(
            controller: _text,
            minLines: 4,
            maxLines: 10,
            autocorrect: false,
            enableSuggestions: false,
            keyboardType: TextInputType.visiblePassword,
            decoration: const InputDecoration(hintText: 'HDFC  5280 xxxx xxxx 1234  09/33  123'),
            onChanged: (_) => _parse(),
          ),
          Gaps.h16,
          for (final f in _found)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Panel(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(
                      f.card == null ? Icons.help_outline_rounded : Icons.check_circle_rounded,
                      color: f.card == null ? c.muted : c.income,
                    ),
                    Gaps.w12,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            f.card?.name ?? 'No saved card ends in ${f.last4}',
                            style: t.titleSmall,
                          ),
                          Text(
                            [
                              '•••• ${f.last4}',
                              if (f.expiry != null) 'exp ${f.expiry}',
                              f.cvv == null ? 'no CVV found' : 'CVV found',
                            ].join(' · '),
                            style: t.bodySmall?.copyWith(color: c.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            onPressed: matched == 0 ? null : _save,
            child: Text(
              matched == 0
                  ? 'No matching cards yet'
                  : 'Save $matched card${matched == 1 ? '' : 's'}',
            ),
          ),
        ),
      ),
    );
  }
}
