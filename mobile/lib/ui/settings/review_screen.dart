import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/database.dart';
import '../../data/ledger.dart';
import '../../data/providers.dart';
import '../entry/entry_form.dart';
import '../widgets.dart';

/// Captured SMS whose account/card digits didn't match anything saved.
class ReviewScreen extends ConsumerWidget {
  const ReviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(reviewProvider).value ?? const <Entry>[];
    return Scaffold(
      appBar: AppBar(title: const Text('Needs review')),
      body: items.isEmpty
          ? const Center(
              child: EmptyHint(
                icon: Icons.task_alt_rounded,
                title: 'All caught up',
                message: 'Every captured SMS is matched to an account.',
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
              children: [
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text(
                    'These bank SMS didn’t match a saved account or card number. Pick where each '
                    'one belongs. Tip: save full account numbers in the Vault so this happens less.',
                  ),
                ),
                for (final e in items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Panel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          EntryTile(e, showDate: true),
                          Gaps.h8,
                          Row(
                            children: [
                              TextButton(
                                onPressed: () async {
                                  if (await confirm(context, title: 'Discard this SMS entry?')) {
                                    await ref.read(ledgerProvider).deleteEntry(e);
                                  }
                                },
                                child: const Text('Discard'),
                              ),
                              const Spacer(),
                              FilledButton(
                                style: FilledButton.styleFrom(minimumSize: const Size(0, 42)),
                                onPressed: () => _assign(context, ref, e),
                                child: const Text('Assign account'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  Future<void> _assign(BuildContext context, WidgetRef ref, Entry e) async {
    HolderRef? picked;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Which account?', style: Theme.of(ctx).textTheme.titleLarge),
              Gaps.h12,
              StatefulBuilder(
                builder: (ctx, set) => HolderPicker(
                  types: const {Holder.bank, Holder.card},
                  selected: picked,
                  onChanged: (h) => set(() => picked = h),
                ),
              ),
              Gaps.h16,
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Assign')),
            ],
          ),
        ),
      ),
    );
    final p = picked;
    if (ok != true || p == null) return;
    if (!context.mounted) return;
    final apply = await _askApply(context, ref, e, p);
    if (apply == null) return;
    await ref.read(ledgerProvider).resolveReview(e, p, apply: apply);
    if (context.mounted) {
      showSnack(context, apply ? 'Balance updated' : 'Recorded without changing the balance');
    }
  }

  /// Shows the balance before/after and lets you choose.
  Future<bool?> _askApply(BuildContext context, WidgetRef ref, Entry e, HolderRef h) async {
    final ledger = ref.read(ledgerProvider);
    final suggested = await ledger.suggestApply(e, h);
    if (!context.mounted) return null;
    final debit = e.kind != EntryKind.income.id;
    String name;
    int now;
    int after;
    String label;
    if (h.type == Holder.bank) {
      final b = (ref.read(banksProvider).value ?? const <Bank>[]).firstWhere((x) => x.id == h.id);
      name = b.name;
      now = b.balance;
      after = debit ? now - e.amount : now + e.amount;
      label = 'Balance';
    } else {
      final c = (ref.read(cardsProvider).value ?? const <CreditCard>[]).firstWhere(
        (x) => x.id == h.id,
      );
      name = '${c.name} ••${c.last4}';
      now = c.spent;
      after = debit ? now + e.amount : now - e.amount;
      label = 'Card dues';
    }
    final when = DateFormat('d MMM, h:mm a').format(entryTime(e));
    return showDialog<bool>(
      context: context,
      builder: (ctx) {
        final t = Theme.of(ctx).textTheme;
        return AlertDialog(
          title: Text('Update $name?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${debit ? 'Paid' : 'Received'} ${rupees(e.amount)} · ${entryTitle(e)} · $when',
                style: t.bodyMedium,
              ),
              Gaps.h12,
              Text('$label now: ${rupees(now)}', style: t.bodyMedium),
              Text('If applied: ${rupees(after)}', style: t.titleSmall),
              Gaps.h12,
              Text(
                suggested
                    ? 'This happened after you last set the balance, so it is probably not '
                          'counted yet.'
                    : 'This happened before you last set the balance, so it is probably '
                          'already included. Choose “Just record” to avoid counting it twice.',
                style: t.bodySmall,
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(suggested ? 'Just record' : 'Just record (suggested)'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(suggested ? 'Update balance (suggested)' : 'Update balance'),
            ),
          ],
        );
      },
    );
  }
}
