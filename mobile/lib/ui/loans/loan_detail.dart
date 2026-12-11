import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/database.dart';
import '../../data/ledger.dart';
import '../../data/loan_math.dart';
import '../../data/providers.dart';
import '../activity/entry_sheet.dart';
import '../widgets.dart';
import 'loan_common.dart';
import 'loan_form.dart';

class LoanDetailScreen extends ConsumerWidget {
  const LoanDetailScreen({super.key, required this.loanId});

  final int loanId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loans = ref.watch(loansProvider).value ?? const <Loan>[];
    final loan = loans.where((l) => l.id == loanId).firstOrNull;
    if (loan == null) return const MissingPage(message: 'This loan was deleted.');
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final type = LoanType.fromId(loan.type);
    final s = LoanStats(loan);
    final entries =
        ref.watch(holderEntriesProvider((type: Holder.loan, id: loan.id))).value ?? const <Entry>[];
    var paidTotal = 0;
    var interestPaid = 0;
    for (final e in entries) {
      if (e.kind == EntryKind.loanEmi.id) {
        paidTotal += e.amount;
        interestPaid += e.interest ?? 0;
      }
    }
    final schedule = LoanMath.schedule(loan.outstanding, loan.rateBps, 0, emiOverride: loan.emi);

    return Scaffold(
      appBar: AppBar(
        title: Text(loan.name),
        actions: [
          IconButton(
            tooltip: 'Edit',
            onPressed: () =>
                Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => LoanFormScreen(existing: loan))),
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
                colors: [type.color, Color.lerp(type.color, Colors.black, 0.5)!],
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
                    Icon(type.icon, color: Colors.white),
                    Gaps.w8,
                    Expanded(
                      child: Text(
                        [if (loan.lender.isNotEmpty) loan.lender, '${type.label} loan'].join(' · '),
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.85)),
                      ),
                    ),
                    if (loan.closed)
                      const Chip(label: Text('Closed'), visualDensity: VisualDensity.compact),
                  ],
                ),
                Gaps.h12,
                Text(
                  'Outstanding',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 12),
                ),
                HeroAmount(loan.outstanding, color: Colors.white, size: 34),
                Gaps.h12,
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: s.repaid,
                    minHeight: 6,
                    color: Colors.white,
                    backgroundColor: Colors.white.withValues(alpha: 0.22),
                  ),
                ),
                Gaps.h8,
                Text(
                  '${(s.repaid * 100).toStringAsFixed(0)}% of ${rupees(loan.principal, paiseDigits: false)} repaid',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 12),
                ),
              ],
            ),
          ),
          Gaps.h12,
          if (!loan.closed)
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => showPayLoanSheet(context, ref, loan),
                    icon: Icon(
                      s.paidThisMonth ? Icons.check_circle_rounded : Icons.event_available_rounded,
                    ),
                    label: Text(s.paidThisMonth ? 'Pay another EMI' : 'Pay EMI'),
                  ),
                ),
                Gaps.w12,
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => showPayLoanSheet(context, ref, loan, prepayment: true),
                    icon: const Icon(Icons.bolt_rounded),
                    label: const Text('Prepay'),
                  ),
                ),
              ],
            ),
          Gaps.h12,
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 2.1,
            children: [
              _Stat('Interest rate', rateLabel(loan.rateBps)),
              _Stat.money('Monthly EMI', loan.emi),
              _Stat(
                'EMIs left',
                s.monthsLeft == null
                    ? 'EMI < interest'
                    : '${s.monthsLeft} · ${tenureLabel(s.monthsLeft!)}',
              ),
              _Stat(
                'Loan-free by',
                s.payoffDate == null ? '—' : DateFormat('MMM yyyy').format(s.payoffDate!),
              ),
              _Stat.money('Interest still to pay', s.interestLeft ?? 0),
              _Stat.money('Next EMI’s interest', s.nextInterest),
              _Stat.money('Paid so far', paidTotal),
              _Stat.money('Interest paid so far', interestPaid),
            ],
          ),
          Gaps.h12,
          Panel(
            child: Column(
              children: [
                _Row('Loan amount', rupees(loan.principal)),
                _Row('Tenure', tenureLabel(loan.tenureMonths)),
                _Row(
                  'Started',
                  DateFormat('d MMM yyyy')
                      .format(DateTime.fromMillisecondsSinceEpoch(loan.startDate)),
                ),
                if (loan.emiDay != null)
                  _Row('EMI date', nextDayLabel(loan.emiDay!, DateTime.now(), verb: 'Next')),
                if (loan.accountNumber.isNotEmpty)
                  _Row(
                    'Account no.',
                    loan.accountNumber,
                    onCopy: () => copyText(context, loan.accountNumber, 'Loan account number'),
                  ),
              ],
            ),
          ),
          if (schedule.isNotEmpty && !loan.closed) ...[
            const SectionTitle('Repayment plan (from today)'),
            Panel(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: ScheduleTable(schedule),
            ),
          ],
          const SectionTitle('Payments'),
          if (entries.isEmpty)
            Panel(
              child: Text(
                'No payments recorded yet. Use “Pay EMI” each month, or let the bank SMS record '
                'the debit and tap “Pay EMI” with “Don’t deduct”.',
                style: t.bodyMedium?.copyWith(color: c.muted),
              ),
            )
          else
            Panel(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Column(
                children: [
                  for (final e in entries)
                    EntryTile(e, showDate: true, onTap: () => showEntrySheet(context, e)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Stat extends ConsumerWidget {
  const _Stat(this.label, this.text) : paise = null;
  const _Stat.money(this.label, int this.paise) : text = null;

  final String label;
  final String? text;
  final int? paise;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.labelMedium?.copyWith(color: c.muted),
          ),
          Gaps.h4,
          if (paise != null)
            MoneyText(paise!, paiseDigits: false, style: t.titleMedium)
          else
            Text(text!, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.titleMedium),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {this.onCopy});

  final String label;
  final String value;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: t.bodyMedium?.copyWith(color: HisabColors.of(context).muted)),
          ),
          Expanded(child: Text(value, style: t.bodyMedium)),
          if (onCopy != null)
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: onCopy,
              icon: const Icon(Icons.copy_rounded, size: 18),
            ),
        ],
      ),
    );
  }
}

/// Year · principal · interest · balance.
class ScheduleTable extends ConsumerWidget {
  const ScheduleTable(this.rows, {super.key});

  final List<ScheduleYear> rows;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final head = t.labelMedium?.copyWith(color: c.muted);
    final hidden = ref.watch(hideAmountsProvider);
    String m(int p) => hidden ? '••••' : compactRupees(p);
    Widget cell(String s, {TextStyle? style, TextAlign align = TextAlign.right}) => Expanded(
      child: Text(s, textAlign: align, style: style ?? t.bodyMedium),
    );
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              cell('Year', style: head, align: TextAlign.left),
              cell('Principal', style: head),
              cell('Interest', style: head),
              cell('Balance', style: head),
            ],
          ),
        ),
        const Divider(),
        for (final r in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                cell('${r.year}', align: TextAlign.left),
                cell(m(r.principal)),
                cell(m(r.interest), style: t.bodyMedium?.copyWith(color: c.expense)),
                cell(m(r.balance)),
              ],
            ),
          ),
      ],
    );
  }
}
