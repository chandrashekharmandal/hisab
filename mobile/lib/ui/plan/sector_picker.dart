import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/categories.dart';
import '../../data/database.dart';
import '../../data/ledger.dart';
import '../../data/providers.dart';
import '../widgets.dart';

/// Sectors an entry of this kind can be put in; empty when the kind decides
/// it (card bills, transfers, investments, loan payments).
List<Category> sectorsFor(Entry e) => switch (EntryKind.fromId(e.kind)) {
  EntryKind.spend => Category.spendCategories,
  EntryKind.income => Category.incomeCategories,
  _ => const [],
};

/// Asks which sector [e] belongs to and saves it. When other payments went
/// to the same merchant, offers to move them too (and to remember it for
/// future SMS).
Future<void> pickEntrySector(BuildContext context, WidgetRef ref, Entry e) async {
  final options = sectorsFor(e);
  if (options.isEmpty) return;
  final ledger = ref.read(ledgerProvider);
  final others = await ledger.sameMerchantCount(e);
  if (!context.mounted) return;
  final picked = await showModalBottomSheet<(Category, bool)>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _SectorSheet(entry: e, options: options, others: others),
  );
  if (picked == null) return;
  final (cat, learn) = picked;
  final n = await ledger.categorize(e, cat, learn: learn);
  if (context.mounted) {
    showSnack(context, 'Moved to ${cat.label}${n > 0 ? ' · $n more from ${e.merchant}' : ''}');
  }
}

class _SectorSheet extends StatefulWidget {
  const _SectorSheet({required this.entry, required this.options, required this.others});

  final Entry entry;
  final List<Category> options;
  final int others;

  @override
  State<_SectorSheet> createState() => _SectorSheetState();
}

class _SectorSheetState extends State<_SectorSheet> {
  bool _learn = true;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final e = widget.entry;
    final current = Category.fromId(e.category);
    final merchant = e.merchant;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Text('Which sector?', style: t.titleLarge),
            Gaps.h4,
            Text(
              '${entryTitle(e)} · ${rupees(e.amount, paiseDigits: false)}',
              style: t.bodyMedium?.copyWith(color: c.muted),
            ),
            Gaps.h16,
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final cat in widget.options)
                  ChoiceChip(
                    avatar: Icon(categoryIcon(cat), size: 18, color: categoryColor(cat)),
                    label: Text(cat.label),
                    selected: cat == current,
                    onSelected: (_) => Navigator.pop(context, (cat, _learn)),
                  ),
              ],
            ),
            if (merchant != null && merchant.isNotEmpty) ...[
              Gaps.h16,
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _learn,
                onChanged: (v) => setState(() => _learn = v),
                title: Text('Always use this for $merchant'),
                subtitle: Text(
                  widget.others > 0
                      ? 'Also moves ${widget.others} other payment${widget.others == 1 ? '' : 's'} '
                            'to $merchant, and new ones from SMS'
                      : 'New payments to $merchant from SMS go here too',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A tappable chip showing [e]'s sector; opens [pickEntrySector].
class SectorChip extends ConsumerWidget {
  const SectorChip(this.e, {super.key});

  final Entry e;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cat = Category.fromId(e.category);
    final fixed = sectorsFor(e).isEmpty;
    return ActionChip(
      avatar: Icon(categoryIcon(cat), size: 18, color: categoryColor(cat)),
      label: Text(cat == Category.other && !fixed ? 'Pick a sector' : cat.label),
      onPressed: fixed ? null : () => pickEntrySector(context, ref, e),
    );
  }
}
