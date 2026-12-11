import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/providers.dart';
import '../../sms/sms_parser_registry.dart';
import '../../sms/tx_enums.dart';
import '../widgets.dart';

/// Paste one or more bank SMS; they are parsed on the phone.
class PasteSmsScreen extends ConsumerStatefulWidget {
  const PasteSmsScreen({super.key});

  @override
  ConsumerState<PasteSmsScreen> createState() => _PasteSmsScreenState();
}

class _PasteSmsScreenState extends ConsumerState<PasteSmsScreen> {
  final _text = TextEditingController();
  List<CapturedSms> _parsed = const [];

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _preview() =>
      setState(() => _parsed = parsePasted(_text.text, ref.read(smsRegistryProvider)));

  Future<void> _import() async {
    final ok = _parsed.where((p) => p.parsed != null).toList();
    final summary = await ref.read(smsSyncProvider).importPasted(ok);
    if (!mounted) return;
    showSnack(context, summary.toString());
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final c = HisabColors.of(context);
    final t = Theme.of(context).textTheme;
    final good = _parsed.where((p) => p.parsed != null).length;
    return Scaffold(
      appBar: AppBar(title: const Text('Paste bank SMS')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
        children: [
          TextField(
            controller: _text,
            minLines: 5,
            maxLines: 12,
            decoration: const InputDecoration(
              hintText: 'Paste one or more SMS. Separate messages with a blank line.',
            ),
            onChanged: (_) => _preview(),
          ),
          Gaps.h16,
          for (final p in _parsed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Panel(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(
                      p.parsed == null ? Icons.block_rounded : Icons.check_circle_rounded,
                      color: p.parsed == null ? c.muted : c.income,
                    ),
                    Gaps.w12,
                    Expanded(
                      child: p.parsed == null
                          ? Text(
                              'Not a completed transaction',
                              style: t.bodyMedium?.copyWith(color: c.muted),
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${p.parsed!.direction == TxDirection.debit ? 'Spent' : 'Received'} '
                                  '${rupees(p.parsed!.amount.paise)}',
                                  style: t.titleSmall,
                                ),
                                Text(
                                  [
                                    p.parsed!.merchant,
                                    if (p.parsed!.lastFour != null) '••${p.parsed!.lastFour}',
                                    p.parsed!.transactionDate,
                                  ].whereType<String>().join(' · '),
                                  style: t.bodySmall?.copyWith(color: c.muted),
                                ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            onPressed: good == 0 ? null : _import,
            child: Text(
              good == 0 ? 'Nothing to add' : 'Add $good transaction${good == 1 ? '' : 's'}',
            ),
          ),
        ),
      ),
    );
  }
}
