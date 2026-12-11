import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../chrome.dart';
import '../widgets.dart';
import 'loan_calculator.dart';
import 'loan_common.dart';
import 'loan_detail.dart';
import 'loan_form.dart';

class LoansScreen extends ConsumerStatefulWidget {
  const LoansScreen({super.key});

  @override
  ConsumerState<LoansScreen> createState() => _LoansScreenState();
}

class _LoansScreenState extends ConsumerState<LoansScreen> {
  bool _showClosed = false;

  void _push(Widget w) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => w));

  @override
  Widget build(BuildContext context) {
    final loans = ref.watch(loansProvider).value ?? const <Loan>[];
    final open = loans.where((l) => !l.closed).toList();
    final closed = loans.where((l) => l.closed).toList();
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
          children: [
            ScreenHeader(
              accent: tabAccents[4],
              eyebrow: 'EMIs & interest',
              title: 'Loans',
              actions: [
                HeaderAction(
                  tooltip: 'EMI calculator',
                  onPressed: () => _push(const LoanCalculatorScreen()),
                  icon: Icons.calculate_rounded,
                ),
                HeaderPill(
                  accent: tabAccents[4],
                  onPressed: () => _push(const LoanFormScreen()),
                  icon: Icons.add_rounded,
                  label: 'Loan',
                ),
              ],
            ),
            Gaps.h16,
            if (open.isEmpty)
              Panel(
                child: EmptyHint(
                  icon: Icons.request_quote_rounded,
                  title: 'No active loans',
                  message:
                      'Add a loan to track what you owe, the interest and every EMI. '
                      'Planning one? Check the EMI first.',
                  action: 'Add a loan',
                  onAction: () => _push(const LoanFormScreen()),
                ),
              )
            else ...[
              _Summary(open),
              Gaps.h16,
              for (final l in open)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _LoanCard(l, onTap: () => _push(LoanDetailScreen(loanId: l.id))),
                ),
            ],
            Gaps.h8,
            Panel(
              onTap: () => _push(const LoanCalculatorScreen()),
              child: Row(
                children: [
                  IconBubble(Icons.calculate_rounded, color: Theme.of(context).colorScheme.primary),
                  Gaps.w12,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('EMI calculator', style: t.titleSmall),
                        Text(
                          'See the EMI, total interest and yearly schedule before you borrow',
                          style: t.bodySmall?.copyWith(color: c.muted),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
            ),
            if (closed.isNotEmpty) ...[
              Gaps.h16,
              TextButton.icon(
                onPressed: () => setState(() => _showClosed = !_showClosed),
                icon: Icon(_showClosed ? Icons.expand_less_rounded : Icons.expand_more_rounded),
                label: Text('Closed loans (${closed.length})'),
              ),
              if (_showClosed)
                for (final l in closed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _LoanCard(l, onTap: () => _push(LoanDetailScreen(loanId: l.id))),
                  ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary(this.loans);

  final List<Loan> loans;

  @override
  Widget build(BuildContext context) {
    var owed = 0;
    var principal = 0;
    var emi = 0;
    var interest = 0;
    var interestKnown = true;
    for (final l in loans) {
      owed += l.outstanding;
      principal += l.principal;
      emi += l.emi;
      final i = LoanStats(l).interestLeft;
      if (i == null) {
        interestKnown = false;
      } else {
        interest += i;
      }
    }
    final repaid = principal <= 0 ? 0.0 : (principal - owed) / principal;
    const purple = Color(0xFF8E5BD8);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF5B2A86), Color(0xFF2B1B5A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: purple.withValues(alpha: 0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'You owe · ${loans.length} active loan${loans.length == 1 ? '' : 's'}',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.8)),
          ),
          Gaps.h8,
          HeroAmount(owed, color: Colors.white, size: 34),
          Gaps.h12,
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: repaid.clamp(0, 1).toDouble(),
              minHeight: 6,
              color: Colors.white,
              backgroundColor: Colors.white.withValues(alpha: 0.2),
            ),
          ),
          Gaps.h8,
          Text(
            '${(repaid * 100).toStringAsFixed(0)}% of ${rupees(principal, paiseDigits: false)} repaid',
            style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 12),
          ),
          Gaps.h16,
          Row(
            children: [
              Expanded(
                child: _Pill(label: 'Monthly EMIs', paise: emi),
              ),
              Gaps.w12,
              Expanded(
                child: _Pill(
                  label: 'Interest left',
                  paise: interest,
                  suffix: interestKnown ? null : '+',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.paise, this.suffix});

  final String label;
  final int paise;
  final String? suffix;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 12)),
          Gaps.h4,
          Row(
            children: [
              Flexible(
                child: MoneyText(
                  paise,
                  paiseDigits: false,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 17,
                  ),
                ),
              ),
              if (suffix != null) Text(suffix!, style: const TextStyle(color: Colors.white)),
            ],
          ),
        ],
      ),
    );
  }
}

class _LoanCard extends StatelessWidget {
  const _LoanCard(this.loan, {required this.onTap});

  final Loan loan;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final type = LoanType.fromId(loan.type);
    final s = LoanStats(loan);
    final day = loan.emiDay;
    final status = loan.closed
        ? 'Closed'
        : s.paidThisMonth
        ? 'EMI paid this month'
        : day == null
        ? 'EMI day not set'
        : nextDayLabel(day, DateTime.now(), verb: 'EMI');
    return Panel(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBubble(type.icon, color: type.color),
              Gaps.w12,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      loan.name,
                      style: t.titleSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      [if (loan.lender.isNotEmpty) loan.lender, '${type.label} loan'].join(' · '),
                      style: t.bodySmall?.copyWith(color: c.muted),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  MoneyText(loan.outstanding, paiseDigits: false, style: t.titleMedium),
                  Text('outstanding', style: t.labelSmall?.copyWith(color: c.muted)),
                ],
              ),
            ],
          ),
          Gaps.h12,
          Meter(fraction: s.repaid, color: type.color),
          Gaps.h8,
          Row(
            children: [
              Expanded(
                child: Text(
                  '${rateLabel(loan.rateBps)} · EMI ${rupees(loan.emi, paiseDigits: false)}'
                  '${s.monthsLeft == null || loan.closed ? '' : ' · ${tenureLabel(s.monthsLeft!)} left'}',
                  style: t.bodySmall,
                ),
              ),
            ],
          ),
          Gaps.h8,
          Row(
            children: [
              Icon(
                s.paidThisMonth || loan.closed ? Icons.check_circle_rounded : Icons.event_rounded,
                size: 16,
                color: s.paidThisMonth || loan.closed ? c.income : c.warn,
              ),
              Gaps.w4,
              Text(status, style: t.labelMedium),
              const Spacer(),
              if (s.payoffDate != null && !loan.closed)
                Text(
                  'Free by ${DateFormat('MMM yyyy').format(s.payoffDate!)}',
                  style: t.labelMedium?.copyWith(color: c.muted),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
