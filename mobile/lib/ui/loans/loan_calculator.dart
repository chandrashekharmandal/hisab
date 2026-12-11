import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/loan_math.dart';
import '../widgets.dart';
import 'loan_common.dart';
import 'loan_detail.dart';
import 'loan_form.dart';

/// EMI calculator: amount, rate and tenure → EMI, interest, schedule.
class LoanCalculatorScreen extends StatefulWidget {
  const LoanCalculatorScreen({super.key});

  @override
  State<LoanCalculatorScreen> createState() => _LoanCalculatorScreenState();
}

class _LoanCalculatorScreenState extends State<LoanCalculatorScreen> {
  // Rupees, hundredths of a percent, years.
  double _amount = 500000;
  double _rateBps = 1050;
  double _years = 5;

  late final _amountText = TextEditingController(text: _amount.toStringAsFixed(0));
  late final _rateText = TextEditingController(
    text: rateLabel(_rateBps.round()).replaceAll('%', ''),
  );
  late final _yearsText = TextEditingController(text: _years.toStringAsFixed(0));

  static const _maxAmount = 20000000.0; // ₹2 Cr

  @override
  void dispose() {
    _amountText.dispose();
    _rateText.dispose();
    _yearsText.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final cs = Theme.of(context).colorScheme;
    final principal = (_amount * 100).round();
    final months = (_years * 12).round();
    final rate = _rateBps.round();
    final emi = LoanMath.emi(principal, rate, months);
    final total = emi * months;
    final interest = total - principal;
    final schedule = LoanMath.schedule(principal, rate, months);
    final pShare = total <= 0 ? 1.0 : principal / total;

    return Scaffold(
      appBar: AppBar(title: const Text('EMI calculator')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(gradient: c.hero, borderRadius: BorderRadius.circular(24)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Monthly EMI', style: TextStyle(color: Colors.white.withValues(alpha: 0.8))),
                Gaps.h4,
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    rupees(emi, paiseDigits: false),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 38,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1,
                    ),
                  ),
                ),
                Gaps.h16,
                ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: SizedBox(
                    height: 10,
                    child: Row(
                      children: [
                        Flexible(
                          flex: (pShare * 1000).round().clamp(1, 1000),
                          child: const ColoredBox(color: Colors.white),
                        ),
                        const SizedBox(width: 2),
                        Flexible(
                          flex: ((1 - pShare) * 1000).round().clamp(1, 1000),
                          child: const ColoredBox(color: Color(0xFFFFB4A2)),
                        ),
                      ],
                    ),
                  ),
                ),
                Gaps.h12,
                Row(
                  children: [
                    Expanded(child: _Out('Principal', principal, Colors.white)),
                    Expanded(child: _Out('Total interest', interest, const Color(0xFFFFB4A2))),
                    Expanded(child: _Out('Total payable', total, null)),
                  ],
                ),
              ],
            ),
          ),
          Gaps.h16,
          _SliderField(
            label: 'Loan amount',
            controller: _amountText,
            prefix: '₹ ',
            display: rupees(principal, paiseDigits: false),
            value: _amount.clamp(10000, _maxAmount),
            min: 10000,
            max: _maxAmount,
            divisions: 1999,
            onSlide: (v) => setState(() {
              _amount = (v / 10000).round() * 10000;
              _amountText.text = _amount.toStringAsFixed(0);
            }),
            onTyped: (s) {
              final v = double.tryParse(s.replaceAll(',', ''));
              if (v != null && v > 0) setState(() => _amount = v);
            },
          ),
          _SliderField(
            label: 'Interest rate (per year)',
            controller: _rateText,
            suffix: '%',
            display: rateLabel(rate),
            value: _rateBps.clamp(100, 3000),
            min: 100,
            max: 3000,
            divisions: 580,
            onSlide: (v) => setState(() {
              _rateBps = (v / 5).round() * 5;
              _rateText.text = rateLabel(_rateBps.round()).replaceAll('%', '');
            }),
            onTyped: (s) {
              final v = parseRate(s);
              if (v != null) setState(() => _rateBps = v.toDouble());
            },
          ),
          _SliderField(
            label: 'Tenure',
            controller: _yearsText,
            suffix: 'years',
            display: tenureLabel(months),
            value: _years.clamp(1, 30),
            min: 1,
            max: 30,
            divisions: 29,
            onSlide: (v) => setState(() {
              _years = v.roundToDouble();
              _yearsText.text = _years.toStringAsFixed(0);
            }),
            onTyped: (s) {
              final v = double.tryParse(s);
              if (v != null && v > 0 && v <= 40) setState(() => _years = v);
            },
          ),
          Gaps.h8,
          Panel(
            color: cs.primaryContainer.withValues(alpha: 0.5),
            child: Row(
              children: [
                Icon(Icons.lightbulb_rounded, color: cs.primary),
                Gaps.w12,
                Expanded(
                  child: Text(
                    interest > 0
                        ? 'You pay ${(interest * 100 / principal).toStringAsFixed(0)}% of the loan '
                              'amount as interest. Each extra year adds more interest; prepaying '
                              'early saves the most.'
                        : 'No interest at 0%.',
                    style: t.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
          if (schedule.isNotEmpty) ...[
            const SectionTitle('Year-by-year'),
            Panel(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: ScheduleTable(schedule),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            onPressed: () => Navigator.of(context).pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => LoanFormScreen(
                  presetPrincipal: principal,
                  presetRateBps: rate,
                  presetMonths: months,
                ),
              ),
            ),
            icon: const Icon(Icons.save_rounded),
            label: const Text('I took this loan · save it'),
          ),
        ),
      ),
    );
  }
}

class _Out extends StatelessWidget {
  const _Out(this.label, this.paise, this.dot);

  final String label;
  final int paise;
  final Color? dot;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          if (dot != null) ...[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: dot, borderRadius: BorderRadius.circular(2)),
            ),
            Gaps.w4,
          ],
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 11.5),
            ),
          ),
        ],
      ),
      Gaps.h4,
      Text(
        compactRupees(paise),
        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16),
      ),
    ],
  );
}

class _SliderField extends StatelessWidget {
  const _SliderField({
    required this.label,
    required this.controller,
    required this.display,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.onSlide,
    required this.onTyped,
    this.prefix,
    this.suffix,
  });

  final String label;
  final TextEditingController controller;
  final String display;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final ValueChanged<double> onSlide;
  final ValueChanged<String> onTyped;
  final String? prefix;
  final String? suffix;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Panel(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(label, style: t.titleSmall)),
                SizedBox(
                  width: 130,
                  child: TextField(
                    controller: controller,
                    textAlign: TextAlign.right,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      isDense: true,
                      prefixText: prefix,
                      suffixText: suffix,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                    ),
                    onChanged: onTyped,
                  ),
                ),
              ],
            ),
            Slider(
              value: value,
              min: min,
              max: max,
              divisions: divisions,
              label: display,
              onChanged: onSlide,
            ),
          ],
        ),
      ),
    );
  }
}
