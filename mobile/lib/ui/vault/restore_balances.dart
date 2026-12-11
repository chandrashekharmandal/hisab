import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../data/seed.dart';
import '../widgets.dart';

/// Puts every bank back to the starting balance from your original data.
Future<void> restoreStartingBalances(BuildContext context, WidgetRef ref) async {
  final seed = await seedBankBalances();
  final banks = ref.read(banksProvider).value ?? const <Bank>[];
  final pairs = <(Bank, int)>[];
  for (final b in banks) {
    final digits = b.accountNumber.replaceAll(RegExp(r'\D'), '');
    final match = seed
        .where(
          (s) => digits.isNotEmpty
              ? s.accountNumber.replaceAll(RegExp(r'\D'), '') == digits
              : s.name.toLowerCase() == b.name.toLowerCase(),
        )
        .firstOrNull;
    if (match != null) pairs.add((b, match.balance));
  }
  if (!context.mounted) return;
  if (pairs.isEmpty) {
    showSnack(context, 'No starting balances found. Use “Set exact balance” on a bank instead.');
    return;
  }
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      final t = Theme.of(ctx).textTheme;
      final c = HisabColors.of(ctx);
      return AlertDialog(
        title: const Text('Restore starting balances?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (b, start) in pairs)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b.name, style: t.titleSmall),
                    Text(
                      '${rupees(b.balance)}  →  ${rupees(start)}',
                      style: t.bodyMedium?.copyWith(color: b.balance == start ? c.muted : null),
                    ),
                  ],
                ),
              ),
            Gaps.h8,
            Text(
              'Entries already in Activity stay as history and won’t change these balances. '
              'New bank SMS from now on update them again.',
              style: t.bodySmall?.copyWith(color: c.muted),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Restore')),
        ],
      );
    },
  );
  if (ok != true) return;
  final ledger = ref.read(ledgerProvider);
  for (final (b, start) in pairs) {
    await ledger.setBankBalance(b.id, start);
  }
  if (context.mounted) showSnack(context, 'Restored ${pairs.length} bank balances');
}

/// Type the balance your bank app shows right now.
Future<void> setExactBalance(BuildContext context, WidgetRef ref, Bank b) async {
  final ctl = TextEditingController(text: amountInput(b.balance));
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Set ${b.name} balance'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Enter what your bank app shows right now.'),
          Gaps.h12,
          TextField(
            controller: ctl,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: amountFormatters,
            decoration: const InputDecoration(prefixText: '₹ '),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
      ],
    ),
  );
  final v = parseAmount(ctl.text);
  ctl.dispose();
  if (ok != true || v == null) return;
  await ref.read(ledgerProvider).setBankBalance(b.id, v);
  if (context.mounted) showSnack(context, '${b.name} set to ${rupees(v)}');
}
