import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/money/money.dart';
import '../../core/theme/app_theme.dart';
import '../../core/util/dates.dart';
import '../../data/database.dart';
import '../../data/ledger.dart';
import '../../data/loan_math.dart';
import '../../data/providers.dart';
import '../entry/entry_form.dart';
import '../widgets.dart';

enum LoanType {
  home('home', 'Home', Icons.home_rounded, Color(0xFF2F80ED)),
  car('car', 'Car', Icons.directions_car_rounded, Color(0xFF0091AD)),
  bike('bike', 'Two-wheeler', Icons.two_wheeler_rounded, Color(0xFF21A365)),
  personal('personal', 'Personal', Icons.person_rounded, Color(0xFF8E5BD8)),
  education('education', 'Education', Icons.school_rounded, Color(0xFFE08A00)),
  gold('gold', 'Gold', Icons.workspace_premium_rounded, Color(0xFFC9A227)),
  business('business', 'Business', Icons.storefront_rounded, Color(0xFFD9487D)),
  other('other', 'Other', Icons.request_quote_rounded, Color(0xFF78809A));

  const LoanType(this.id, this.label, this.icon, this.color);
  final String id;
  final String label;
  final IconData icon;
  final Color color;

  static LoanType fromId(String? id) =>
      values.firstWhere((t) => t.id == id, orElse: () => LoanType.other);
}

/// "10.50%" from hundredths of a percent.
String rateLabel(int bps) {
  final whole = bps ~/ 100;
  final frac = bps % 100;
  if (frac == 0) return '$whole%';
  return '$whole.${frac.toString().padLeft(2, '0').replaceFirst(RegExp(r'0$'), '')}%';
}

/// "10.5" → 1050.
int? parseRate(String text) {
  final m = Money.tryParse(text.replaceAll('%', '').trim());
  if (m == null || m.paise < 0 || m.paise > 6000) return null;
  return m.paise;
}

String tenureLabel(int months) {
  final y = months ~/ 12;
  final m = months % 12;
  if (y == 0) return '$m mo';
  if (m == 0) return '$y yr';
  return '$y yr $m mo';
}

/// Derived numbers for one loan.
class LoanStats {
  LoanStats(this.loan)
    : monthsLeft = LoanMath.monthsLeft(loan.outstanding, loan.rateBps, loan.emi),
      interestLeft = LoanMath.interestLeft(loan.outstanding, loan.rateBps, loan.emi),
      nextInterest = LoanMath.monthlyInterest(loan.outstanding, loan.rateBps);

  final Loan loan;
  final int? monthsLeft;
  final int? interestLeft;
  final int nextInterest;

  double get repaid =>
      loan.principal <= 0 ? 0 : ((loan.principal - loan.outstanding) / loan.principal).clamp(0, 1);

  DateTime? get payoffDate {
    final m = monthsLeft;
    if (m == null) return null;
    final now = DateTime.now();
    return DateTime(now.year, now.month + m, loan.emiDay ?? 1);
  }

  bool get paidThisMonth => loan.lastEmiMonth == YearMonth.now().toApi();
}

/// Bottom sheet to record an EMI or a prepayment.
Future<void> showPayLoanSheet(
  BuildContext context,
  WidgetRef ref,
  Loan loan, {
  bool prepayment = false,
}) async {
  final amount = TextEditingController(text: prepayment ? '' : amountInput(loan.emi));
  final interest = TextEditingController(
    text: prepayment ? '0' : amountInput(LoanMath.monthlyInterest(loan.outstanding, loan.rateBps)),
  );
  HolderRef? bank;
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: StatefulBuilder(
            builder: (ctx, set) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  prepayment ? 'Prepay ${loan.name}' : 'Pay EMI · ${loan.name}',
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                Gaps.h16,
                TextField(
                  controller: amount,
                  autofocus: prepayment,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: amountFormatters,
                  decoration: const InputDecoration(labelText: 'Amount paid', prefixText: '₹ '),
                ),
                Gaps.h12,
                TextField(
                  controller: interest,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: amountFormatters,
                  decoration: InputDecoration(
                    labelText: 'Interest part',
                    prefixText: '₹ ',
                    helperText: prepayment
                        ? 'A prepayment goes fully to the principal'
                        : 'Estimated from ${rateLabel(loan.rateBps)} on what you owe',
                  ),
                ),
                Gaps.h16,
                Text(
                  'Paid from',
                  style: Theme.of(ctx).textTheme.labelLarge
                      ?.copyWith(color: HisabColors.of(ctx).muted),
                ),
                Gaps.h8,
                HolderPicker(
                  types: const {Holder.bank},
                  selected: bank,
                  allowNone: true,
                  noneLabel: 'Don’t deduct (SMS has it)',
                  onChanged: (h) => set(() => bank = h),
                ),
                Gaps.h16,
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(prepayment ? 'Record prepayment' : 'Record EMI'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  final paid = parseAmount(amount.text);
  final intr = parseAmount(interest.text) ?? 0;
  amount.dispose();
  interest.dispose();
  if (ok != true) return;
  if (paid == null || paid <= 0) {
    if (context.mounted) showSnack(context, 'Enter the amount paid');
    return;
  }
  await ref
      .read(ledgerProvider)
      .payLoan(
        loan,
        amount: paid,
        interest: intr > paid ? paid : intr,
        fromBank: bank,
        prepayment: prepayment,
      );
  if (context.mounted) {
    showSnack(context, '${rupees(paid - intr, paiseDigits: false)} off ${loan.name}');
  }
}
