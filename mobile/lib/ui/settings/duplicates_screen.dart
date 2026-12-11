import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../widgets.dart';

/// Pairs of entries that look like the same payment recorded twice.
final duplicatesProvider = StreamProvider<List<(Entry, Entry)>>((ref) {
  final ledger = ref.watch(ledgerProvider);
  final db = ledger.db;
  return db
      .customSelect('SELECT 1', readsFrom: {db.entries, db.prefs})
      .watch()
      .asyncMap((_) => ledger.suspectedDuplicates());
});

class DuplicatesScreen extends ConsumerWidget {
  const DuplicatesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pairs = ref.watch(duplicatesProvider).value ?? const <(Entry, Entry)>[];
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    String how(Entry e) => switch (e.source) {
      'sms' => 'Bank SMS',
      'notif' => 'App notification',
      'wa' => 'WhatsApp',
      'sip' => 'Auto SIP',
      _ => 'Added by you',
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Possible duplicates')),
      body: pairs.isEmpty
          ? const Center(
              child: EmptyHint(
                icon: Icons.verified_rounded,
                title: 'No duplicates found',
                message: 'Every payment is counted once.',
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
              children: [
                Text(
                  'These look like the same payment recorded twice (same amount, same account, '
                  'close in time). Removing one also undoes its effect on your balance.',
                  style: t.bodyMedium?.copyWith(color: c.muted),
                ),
                Gaps.h12,
                for (final (a, b) in pairs)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Panel(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(how(a), style: t.labelSmall?.copyWith(color: c.muted)),
                          EntryTile(a, showDate: true),
                          const Divider(),
                          Text(how(b), style: t.labelSmall?.copyWith(color: c.muted)),
                          EntryTile(b, showDate: true),
                          Gaps.h8,
                          Row(
                            children: [
                              TextButton(
                                onPressed: () => ref.read(ledgerProvider).markNotDuplicate(a, b),
                                child: const Text('Both are real'),
                              ),
                              const Spacer(),
                              FilledButton(
                                style: FilledButton.styleFrom(minimumSize: const Size(0, 42)),
                                onPressed: () async {
                                  // Keep the one with more detail (an account, a merchant).
                                  int score(Entry e) =>
                                      (e.fromType != null || e.toType != null ? 2 : 0) +
                                      (e.merchant != null ? 1 : 0) +
                                      (e.source == 'sms' ? 1 : 0);
                                  final drop = score(a) >= score(b) ? b : a;
                                  await ref.read(ledgerProvider).deleteEntry(drop);
                                  if (context.mounted) showSnack(context, 'Duplicate removed');
                                },
                                child: const Text('Remove duplicate'),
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
}
