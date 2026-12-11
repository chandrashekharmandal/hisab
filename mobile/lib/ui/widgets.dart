import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../core/money/money.dart';
import '../core/theme/app_theme.dart';
import '../data/categories.dart';
import '../data/database.dart';
import '../data/ledger.dart';
import '../data/providers.dart';

// ------------------------------------------------------------------ money

/// "Hide amounts" privacy switch (eye icon on Home).
final hideAmountsProvider = Provider<bool>(
  (ref) => ref.watch(prefProvider('hideAmounts')).value == 'on',
);

String rupees(int paise, {bool paiseDigits = true, bool plus = false}) {
  final m = Money(paise);
  final s = m.format(showPlus: plus);
  if (!paiseDigits || paise % 100 == 0) return s.substring(0, s.length - 3);
  return s;
}

String compactRupees(int paise) => Money(paise).formatCompact();

/// Money with tabular digits that respects "Hide amounts".
class MoneyText extends ConsumerWidget {
  const MoneyText(
    this.paise, {
    super.key,
    this.style,
    this.paiseDigits = true,
    this.compact = false,
    this.plus = false,
    this.color,
    this.textAlign,
  });

  final int paise;
  final TextStyle? style;
  final bool paiseDigits;
  final bool compact;
  final bool plus;
  final Color? color;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hidden = ref.watch(hideAmountsProvider);
    final text = hidden
        ? '₹ • • • •'
        : compact
        ? compactRupees(paise)
        : rupees(paise, paiseDigits: paiseDigits, plus: plus);
    final base = style ?? DefaultTextStyle.of(context).style;
    return Text(
      text,
      textAlign: textAlign,
      maxLines: 1,
      overflow: TextOverflow.fade,
      softWrap: false,
      style: base.copyWith(
        color: color ?? base.color,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

/// Large number with smaller paise: ₹2,02,153.<small>68</small>.
class HeroAmount extends ConsumerWidget {
  const HeroAmount(this.paise, {super.key, this.color, this.size = 40});

  final int paise;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hidden = ref.watch(hideAmountsProvider);
    final style = TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w700,
      letterSpacing: -1.2,
      color: color,
      height: 1.1,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    if (hidden) return Text('₹ • • • • •', style: style);
    final full = Money(paise).format();
    final dot = full.lastIndexOf('.');
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: full.substring(0, dot)),
            TextSpan(
              text: full.substring(dot),
              style: style.copyWith(fontSize: size * 0.55, letterSpacing: 0),
            ),
          ],
        ),
        style: style,
      ),
    );
  }
}

// ------------------------------------------------------------------ layout

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding, this.onTap, this.color});

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: color,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding ?? const EdgeInsets.all(Insets.lg), child: child),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.action, this.onAction, this.trailing});

  final String title;
  final String? action;
  final VoidCallback? onAction;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 0, 8),
      child: Row(
        children: [
          Expanded(child: Text(title, style: t.titleMedium)),
          ?trailing,
          if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
        ],
      ),
    );
  }
}

class IconBubble extends StatelessWidget {
  const IconBubble(this.icon, {super.key, required this.color, this.size = 42});

  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: dark ? 0.22 : 0.12),
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Icon(icon, color: color, size: size * 0.5),
    );
  }
}

class EmptyHint extends StatelessWidget {
  const EmptyHint({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? message;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconBubble(icon, color: Theme.of(context).colorScheme.primary, size: 64),
          Gaps.h16,
          Text(title, style: t.titleMedium, textAlign: TextAlign.center),
          if (message != null) ...[
            Gaps.h8,
            Text(
              message!,
              style: t.bodyMedium?.copyWith(color: c.muted),
              textAlign: TextAlign.center,
            ),
          ],
          if (action != null) ...[
            Gaps.h16,
            FilledButton.tonal(onPressed: onAction, child: Text(action!)),
          ],
        ],
      ),
    );
  }
}

/// A thin progress bar with rounded ends.
class Meter extends StatelessWidget {
  const Meter({super.key, required this.fraction, required this.color, this.height = 6});

  final double fraction;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: LinearProgressIndicator(
        value: fraction.clamp(0, 1).toDouble(),
        minHeight: height,
        color: color,
        backgroundColor: color.withValues(alpha: 0.15),
      ),
    );
  }
}

// ------------------------------------------------------------------ categories

IconData categoryIcon(Category c) => switch (c) {
  Category.food => Icons.restaurant_rounded,
  Category.groceries => Icons.local_grocery_store_rounded,
  Category.shopping => Icons.shopping_bag_rounded,
  Category.travel => Icons.directions_car_rounded,
  Category.fuel => Icons.local_gas_station_rounded,
  Category.bills => Icons.receipt_long_rounded,
  Category.rent => Icons.home_rounded,
  Category.entertainment => Icons.movie_rounded,
  Category.health => Icons.favorite_rounded,
  Category.education => Icons.school_rounded,
  Category.emi => Icons.account_balance_rounded,
  Category.cash => Icons.local_atm_rounded,
  Category.personal => Icons.spa_rounded,
  Category.gifts => Icons.card_giftcard_rounded,
  Category.other => Icons.category_rounded,
  Category.salary => Icons.work_rounded,
  Category.refund => Icons.replay_rounded,
  Category.interest => Icons.savings_rounded,
  Category.received => Icons.call_received_rounded,
  Category.loanTaken => Icons.request_quote_rounded,
  Category.cardBill => Icons.credit_score_rounded,
  Category.transfer => Icons.swap_horiz_rounded,
  Category.investment => Icons.trending_up_rounded,
  Category.lent => Icons.call_made_rounded,
  Category.borrowed => Icons.call_received_rounded,
  Category.settle => Icons.handshake_rounded,
};

Color categoryColor(Category c) => switch (c) {
  Category.food => const Color(0xFFF2711C),
  Category.groceries => const Color(0xFF21A365),
  Category.shopping => const Color(0xFFD9487D),
  Category.travel => const Color(0xFF2F80ED),
  Category.fuel => const Color(0xFFB7791F),
  Category.bills => const Color(0xFF7B61FF),
  Category.rent => const Color(0xFF8D6E63),
  Category.entertainment => const Color(0xFFE5484D),
  Category.health => const Color(0xFFE5484D),
  Category.education => const Color(0xFF0091AD),
  Category.emi => const Color(0xFF5A6ACF),
  Category.cash => const Color(0xFF3E9C5A),
  Category.personal => const Color(0xFFC05BD6),
  Category.gifts => const Color(0xFFE66A9A),
  Category.other => const Color(0xFF78809A),
  Category.salary => const Color(0xFF0E8A4F),
  Category.refund => const Color(0xFF0E8A4F),
  Category.interest => const Color(0xFF0E8A4F),
  Category.received => const Color(0xFF0E8A4F),
  Category.loanTaken => const Color(0xFF8E5BD8),
  Category.cardBill => const Color(0xFF4F46E5),
  Category.transfer => const Color(0xFF4F46E5),
  Category.investment => const Color(0xFFEB6834),
  Category.lent => const Color(0xFF1BAF7A),
  Category.borrowed => const Color(0xFFE08A00),
  Category.settle => const Color(0xFF1BAF7A),
};

// ------------------------------------------------------------------ banks

/// Brand-ish colour and short code for a bank name.
({Color color, String code}) bankBrand(String name) {
  final n = name.toLowerCase();
  if (n.contains('hdfc')) return (color: const Color(0xFF004C8F), code: 'HDFC');
  if (n.contains('icici')) return (color: const Color(0xFFAE282E), code: 'ICICI');
  if (n.contains('axis')) return (color: const Color(0xFF97144D), code: 'AXIS');
  if (n.contains('kotak')) return (color: const Color(0xFFED1C24), code: 'KOTAK');
  if (n.contains('airtel')) return (color: const Color(0xFFE40000), code: 'AIRTEL');
  if (RegExp(r'\bsbi\b|state bank').hasMatch(n)) {
    return (color: const Color(0xFF22409A), code: 'SBI');
  }
  if (n.contains('yes')) return (color: const Color(0xFF0060AA), code: 'YES');
  if (n.contains('idfc')) return (color: const Color(0xFF9C1D26), code: 'IDFC');
  final words = name.trim().split(RegExp(r'\s+'));
  final code = words.isEmpty || words.first.isEmpty
      ? '?'
      : words.take(2).map((w) => w[0].toUpperCase()).join();
  return (color: const Color(0xFF4F46E5), code: code);
}

class BankAvatar extends StatelessWidget {
  const BankAvatar(this.name, {super.key, this.size = 44});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final b = bankBrand(name);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [b.color, Color.lerp(b.color, Colors.black, 0.25)!],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: FittedBox(
          child: Text(
            b.code,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.3,
            ),
          ),
        ),
      ),
    );
  }
}

String maskTail(String number, {int show = 4}) {
  final d = number.replaceAll(RegExp(r'\s'), '');
  if (d.length <= show) return d;
  return '•••• ${d.substring(d.length - show)}';
}

// ------------------------------------------------------------------ entries

/// Names for the from/to side of entries.
class HolderNames {
  HolderNames(WidgetRef ref)
    : banks = ref.watch(banksProvider).value ?? const [],
      cards = ref.watch(cardsProvider).value ?? const [],
      funds = ref.watch(fundsProvider).value ?? const [],
      stocks = ref.watch(stocksProvider).value ?? const [],
      loans = ref.watch(loansProvider).value ?? const [];

  final List<Bank> banks;
  final List<Loan> loans;
  final List<CreditCard> cards;
  final List<Fund> funds;
  final List<Stock> stocks;

  String? name(String? type, int? id) {
    if (type == null || id == null) return null;
    String? find<T>(List<T> xs, int Function(T) idOf, String Function(T) n) {
      for (final x in xs) {
        if (idOf(x) == id) return n(x);
      }
      return null;
    }

    return switch (Holder.fromId(type)) {
      Holder.bank => find(banks, (b) => b.id, (b) => b.name),
      Holder.card => find(cards, (c) => c.id, (c) => '${c.name} ••${c.last4}'),
      Holder.fund => find(funds, (f) => f.id, (f) => f.name),
      Holder.stock => find(stocks, (s) => s.id, (s) => s.name),
      Holder.loan => find(loans, (l) => l.id, (l) => l.name),
      null => null,
    };
  }

  String subtitle(Entry e) {
    final kind = EntryKind.fromId(e.kind);
    final from = name(e.fromType, e.fromId);
    final to = name(e.toType, e.toId);
    final side = switch (kind) {
      EntryKind.spend => from,
      EntryKind.income => to,
      EntryKind.cardBill ||
      EntryKind.transfer ||
      EntryKind.invest ||
      EntryKind.loanEmi => [from, to].whereType<String>().join(' → '),
    };
    return [
      if (side != null && side.isNotEmpty) side,
      DateFormat('h:mm a').format(entryTime(e)),
    ].join(' · ');
  }
}

DateTime entryTime(Entry e) => DateTime.fromMillisecondsSinceEpoch(e.at);

/// +1 money came in (green), −1 went out, 0 moved between your own accounts.
int entrySign(Entry e) => switch (EntryKind.fromId(e.kind)) {
  EntryKind.spend || EntryKind.loanEmi => -1,
  EntryKind.income => 1,
  EntryKind.cardBill || EntryKind.transfer || EntryKind.invest => 0,
};

String entryTitle(Entry e) {
  final m = e.merchant;
  if (m != null && m.isNotEmpty) return m;
  final n = e.note;
  if (n != null && n.isNotEmpty) return n;
  return Category.fromId(e.category).label;
}

class EntryTile extends ConsumerWidget {
  const EntryTile(this.entry, {super.key, this.onTap, this.showDate = false});

  final Entry entry;
  final VoidCallback? onTap;
  final bool showDate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final names = HolderNames(ref);
    final c = HisabColors.of(context);
    final t = Theme.of(context).textTheme;
    final cat = Category.fromId(entry.category);
    final sign = entrySign(entry);
    final auto = entry.source != 'manual';
    var sub = names.subtitle(entry);
    if (showDate) sub = '${DateFormat('d MMM').format(entryTime(entry))} · $sub';
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
        child: Row(
          children: [
            IconBubble(categoryIcon(cat), color: categoryColor(cat)),
            Gaps.w12,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entryTitle(entry),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: t.titleSmall,
                  ),
                  Gaps.h4,
                  Row(
                    children: [
                      if (auto) ...[
                        Icon(
                          switch (entry.source) {
                            'sip' => Icons.autorenew_rounded,
                            'notif' => Icons.notifications_active_rounded,
                            'wa' => Icons.chat_rounded,
                            'app' => Icons.shopping_bag_rounded,
                            _ => Icons.bolt_rounded,
                          },
                          size: 14,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        Gaps.w4,
                      ],
                      Expanded(
                        child: Text(
                          sub,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: t.bodySmall?.copyWith(color: c.muted),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Gaps.w8,
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                MoneyText(
                  sign == 0 ? entry.amount : entry.amount * sign,
                  plus: sign > 0,
                  style: t.titleSmall,
                  color: sign > 0 ? c.income : null,
                ),
                if (!entry.applied && !entry.needsReview) ...[
                  Gaps.h4,
                  Text('history', style: t.labelSmall?.copyWith(color: c.muted)),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ helpers

void showSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  String? message,
  String action = 'Delete',
  bool destructive = true,
}) async {
  final cs = Theme.of(context).colorScheme;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: message == null ? null : Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(
          style: destructive ? FilledButton.styleFrom(backgroundColor: cs.error) : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return ok ?? false;
}

Future<void> copyText(BuildContext context, String text, String what) async {
  await Clipboard.setData(ClipboardData(text: text));
  await HapticFeedback.selectionClick();
  if (context.mounted) showSnack(context, '$what copied');
}

/// Parses a typed amount ("1,200.50") into paise; null if invalid/empty.
int? parseAmount(String text) {
  final m = Money.tryParse(text, allowGrouping: true);
  return m?.paise;
}

String amountInput(int paise) => paise == 0 ? '' : Money(paise).toInputText();

final amountFormatters = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))];

/// "Due in 5 days" style label for a day of month.
String nextDayLabel(int day, DateTime now, {String verb = 'Due'}) {
  DateTime at(int y, int m) {
    final last = DateTime(y, m + 1, 0).day;
    return DateTime(y, m, day > last ? last : day);
  }

  final today = DateTime(now.year, now.month, now.day);
  var next = at(now.year, now.month);
  if (next.isBefore(today)) next = at(now.year, now.month + 1);
  final days = next.difference(today).inDays;
  if (days == 0) return '$verb today';
  if (days == 1) return '$verb tomorrow';
  return '$verb ${DateFormat('d MMM').format(next)} · in $days days';
}

/// Shown instead of a page whose data is still loading or was deleted
/// meanwhile, so there is always a title bar with a way back.
class MissingPage extends StatelessWidget {
  const MissingPage({super.key, this.loading = false, this.message = 'This was deleted.'});

  final bool loading;
  final String message;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: Center(
      child: loading
          ? const CircularProgressIndicator()
          : EmptyHint(icon: Icons.inventory_2_outlined, title: message),
    ),
  );
}
