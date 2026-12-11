import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/categories.dart';
import '../../data/database.dart';
import '../../data/ledger.dart';
import '../../data/providers.dart';
import '../entry/entry_form.dart';
import '../plan/sector_picker.dart';
import '../widgets.dart';
import 'app_spends.dart';

Future<void> showEntrySheet(BuildContext context, Entry e) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  builder: (_) => _EntrySheet(e),
);

class _EntrySheet extends ConsumerWidget {
  const _EntrySheet(this.initial);

  final Entry initial;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Live, so a new sector or app shows straight away.
    final e = ref.watch(entryProvider(initial.id)).value ?? initial;
    final names = HolderNames(ref);
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final cat = Category.fromId(e.category);
    final kind = EntryKind.fromId(e.kind);
    final sign = entrySign(e);
    final rows = <(String, String)>[
      ('Type', kind.label),
      if (names.name(e.fromType, e.fromId) case final f?) ('From', f),
      if (names.name(e.toType, e.toId) case final to?) ('To', to),
      ('When', DateFormat('EEE, d MMM yyyy · h:mm a').format(entryTime(e))),
      (
        'Recorded',
        switch (e.source) {
          'sms' =>
            e.twinned
                ? 'Automatically from bank SMS (app notification matched)'
                : 'Automatically from bank SMS',
          'wa' => 'Automatically from a WhatsApp message',
          'app' =>
            e.applied
                ? 'From the app’s notification, paid from your account'
                : 'From the app’s notification (no bank message yet, balance unchanged)',
          'notif' =>
            e.twinned
                ? 'Automatically from a payment app notification (SMS matched)'
                : 'Automatically from a payment app notification',
          'sip' => 'Automatic monthly SIP',
          'statement' => 'From a statement PDF',
          _ => 'By you',
        },
      ),
      if (e.note case final n? when n.isNotEmpty) ('Note', n),
      if (!e.applied)
        ('Balance', 'Not applied: older than the balance you entered, kept as history'),
    ];
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: IconBubble(categoryIcon(cat), color: categoryColor(cat), size: 56)),
            Gaps.h12,
            Text(entryTitle(e), textAlign: TextAlign.center, style: t.titleMedium),
            Gaps.h4,
            Center(
              child: MoneyText(
                sign == 0 ? e.amount : e.amount * sign,
                plus: sign > 0,
                style: t.headlineMedium,
                color: sign > 0 ? c.income : null,
              ),
            ),
            Gaps.h16,
            for (final (k, v) in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 96,
                      child: Text(k, style: t.bodyMedium?.copyWith(color: c.muted)),
                    ),
                    Expanded(child: Text(v, style: t.bodyMedium)),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 96,
                    child: Text('Sector', style: t.bodyMedium?.copyWith(color: c.muted)),
                  ),
                  SectorChip(e),
                ],
              ),
            ),
            if (kind == EntryKind.spend || kind == EntryKind.income) ...[
              Gaps.h8,
              Row(
                children: [
                  SizedBox(
                    width: 96,
                    child: Text('App', style: t.bodyMedium?.copyWith(color: c.muted)),
                  ),
                  ActionChip(
                    avatar: entryApp(e) == null
                        ? const Icon(Icons.add_rounded, size: 18)
                        : AppBadge(entryApp(e)!, size: 22),
                    label: Text(entryApp(e)?.name ?? (e.app == '-' ? 'Not an app' : 'Tag an app')),
                    onPressed: () => pickEntryApp(context, ref, e),
                  ),
                ],
              ),
            ],
            Gaps.h16,
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final ok = await confirm(
                        context,
                        title: 'Delete this entry?',
                        message: e.applied
                            ? 'Balances will be changed back.'
                            : 'Balances are not affected.',
                      );
                      if (!ok || !context.mounted) return;
                      await ref.read(ledgerProvider).deleteEntry(e);
                      if (context.mounted) Navigator.pop(context);
                    },
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: const Text('Delete'),
                  ),
                ),
                Gaps.w12,
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      Navigator.of(
                        context,
                      ).push(MaterialPageRoute<void>(builder: (_) => EntryFormScreen(existing: e)));
                    },
                    icon: const Icon(Icons.edit_rounded),
                    label: const Text('Edit'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
