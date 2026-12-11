import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/ledger.dart';
import '../../sms/sms_channel.dart';
import '../settings/paste_sms_screen.dart';
import 'entry_form.dart';

/// Scroll-controlled so the sheet grows to fit every tile (and scrolls on
/// small screens) instead of being cut at half the screen.
Future<void> showQuickAdd(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  builder: (ctx) => ConstrainedBox(
    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.9),
    child: const _QuickAddSheet(),
  ),
);

class _QuickAddSheet extends StatelessWidget {
  const _QuickAddSheet();

  @override
  Widget build(BuildContext context) {
    final c = HisabColors.of(context);
    final cs = Theme.of(context).colorScheme;
    final items = [
      (EntryKind.spend, 'Spend', 'From a bank or card', c.expense),
      (EntryKind.income, 'Add money', 'Salary, refund, received', c.income),
      (EntryKind.cardBill, 'Pay card bill', 'Bank → credit card', cs.primary),
      (EntryKind.invest, 'Invest', 'SIP, lumpsum, stocks', c.funds),
      (EntryKind.transfer, 'Transfer', 'Between your banks', c.cash),
      (EntryKind.loanEmi, 'Loan EMI', 'Pay towards a loan', const Color(0xFF8E5BD8)),
    ];
    void open(EntryKind k) {
      Navigator.pop(context);
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EntryFormScreen(kind: k)));
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Add', style: Theme.of(context).textTheme.titleLarge),
            Gaps.h16,
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 2.0,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (final (kind, title, sub, color) in items)
                  _Tile(
                    icon: kindIcon(kind),
                    title: title,
                    sub: sub,
                    color: color,
                    onTap: () => open(kind),
                  ),
                _Tile(
                  icon: Icons.sms_rounded,
                  title: 'Paste bank SMS',
                  sub: SmsChannel.isSupported ? 'If one was missed' : 'Parse SMS text',
                  color: cs.tertiary,
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.of(context)
                        .push(MaterialPageRoute<void>(builder: (_) => const PasteSmsScreen()));
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.title,
    required this.sub,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String sub;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: color.withValues(alpha: dark ? 0.18 : 0.09),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color),
              const Spacer(),
              Text(title, style: Theme.of(context).textTheme.titleSmall),
              Text(
                sub,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: HisabColors.of(context).muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
