import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/database.dart';
import '../../data/ledger.dart';
import '../../data/providers.dart';
import '../../statement/pdf_reader.dart';
import '../../statement/statement_import.dart';
import '../../statement/statement_parser.dart';
import '../widgets.dart';

final statementPasswordProvider = Provider<StatementPassword>(
  (ref) => StatementPassword(ref.watch(secretStoreProvider)),
);

final statementImporterProvider = Provider<StatementImporter>(
  (ref) => StatementImporter(ref.watch(ledgerProvider)),
);

/// Pick a statement PDF, open it (with the saved password, or ask once),
/// read its rows and show what importing it would do.
Future<void> importStatementPdf(BuildContext context, WidgetRef ref, {HolderRef? holder}) async {
  final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['pdf']);
  if (file == null || !context.mounted) return;
  final bytes = await file.readAsBytes();
  final store = ref.read(statementPasswordProvider);
  var password = await store.read();
  List<String>? lines;
  while (lines == null) {
    try {
      lines = await readPdfLines(bytes, password: password);
    } on PdfPasswordNeeded catch (e) {
      if (!context.mounted) return;
      final typed = await _askPassword(context, wrong: e.triedSaved || password != null);
      if (typed == null) return;
      password = typed.$1;
      if (typed.$2) await store.save(typed.$1);
    } on Object catch (e) {
      if (context.mounted) showSnack(context, 'Couldn’t read this PDF ($e)');
      return;
    }
  }
  final parsed = StatementParser.parse(lines);
  if (!context.mounted) return;
  if (parsed.rows.isEmpty) {
    showSnack(
      context,
      'No transactions found in ${file.name}. It may be a scanned image, or a layout Hisab '
      'doesn’t know yet.',
    );
    return;
  }
  final guess = holder ?? await ref.read(statementImporterProvider).guessHolder(parsed);
  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => StatementImportScreen(statement: parsed, holder: guess, fileName: file.name),
    ),
  );
}

/// (password, remember)
Future<(String, bool)?> _askPassword(BuildContext context, {required bool wrong}) async {
  final ctl = TextEditingController();
  var remember = true;
  var hide = true;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: const Text('Statement password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              wrong
                  ? 'That password didn’t open this PDF. Try again.'
                  : 'This PDF is locked. Type the password your bank gave you.',
            ),
            Gaps.h12,
            TextField(
              controller: ctl,
              autofocus: true,
              obscureText: hide,
              onSubmitted: (_) => Navigator.pop(ctx, true),
              decoration: InputDecoration(
                labelText: 'Password',
                suffixIcon: IconButton(
                  onPressed: () => setState(() => hide = !hide),
                  icon: Icon(hide ? Icons.visibility_rounded : Icons.visibility_off_rounded),
                ),
              ),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: remember,
              onChanged: (v) => setState(() => remember = v ?? true),
              title: const Text('Remember for every statement'),
              subtitle: const Text('Kept in the phone’s keystore, never in backups'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Open')),
        ],
      ),
    ),
  );
  final text = ctl.text;
  ctl.dispose();
  if (ok != true || text.isEmpty) return null;
  return (text, remember);
}

/// Change or forget the saved statement password (Settings).
Future<void> editStatementPassword(BuildContext context, WidgetRef ref) async {
  final store = ref.read(statementPasswordProvider);
  final has = await store.read() != null;
  if (!context.mounted) return;
  final choice = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Statement PDF password'),
      content: Text(
        has
            ? 'A password is saved and used to open every statement PDF.'
            : 'No password saved yet. You’ll be asked the first time you open a locked PDF.',
      ),
      actions: [
        if (has)
          TextButton(onPressed: () => Navigator.pop(ctx, 'clear'), child: const Text('Forget it')),
        TextButton(onPressed: () => Navigator.pop(ctx, 'set'), child: const Text('Set new')),
        FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Done')),
      ],
    ),
  );
  if (!context.mounted) return;
  if (choice == 'clear') {
    await store.clear();
    if (context.mounted) showSnack(context, 'Statement password forgotten');
  } else if (choice == 'set') {
    final typed = await _askPassword(context, wrong: false);
    if (typed == null) return;
    await store.save(typed.$1);
    if (context.mounted) showSnack(context, 'Statement password saved');
  }
}

/// What the statement says against what Hisab has, before anything changes.
class StatementImportScreen extends ConsumerStatefulWidget {
  const StatementImportScreen({
    super.key,
    required this.statement,
    required this.holder,
    required this.fileName,
  });

  final ParsedStatement statement;
  final HolderRef? holder;
  final String fileName;

  @override
  ConsumerState<StatementImportScreen> createState() => _StatementImportScreenState();
}

class _StatementImportScreenState extends ConsumerState<StatementImportScreen> {
  HolderRef? _holder;
  ImportPlan? _plan;
  final _skip = <StatementRow>{};
  final _remove = <int>{};
  bool _busy = false;
  bool _showMatched = false;

  @override
  void initState() {
    super.initState();
    _holder = widget.holder;
    _load();
  }

  Future<void> _load() async {
    final h = _holder;
    if (h == null) return setState(() => _plan = null);
    final p = await ref.read(statementImporterProvider).plan(widget.statement, h);
    if (!mounted) return;
    setState(() {
      _plan = p;
      _skip.clear();
      // Added by an earlier statement import but missing from this one:
      // that import misread the PDF, so they start ticked.
      _remove
        ..clear()
        ..addAll([
          for (final e in p.extra)
            if (e.source == 'statement') e.id,
        ]);
    });
  }

  Future<void> _apply() async {
    final p = _plan;
    if (p == null) return;
    setState(() => _busy = true);
    final r = await ref.read(statementImporterProvider).apply(p, skip: _skip, remove: _remove);
    if (!mounted) return;
    Navigator.pop(context);
    showSnack(
      context,
      [
        '${r.added} added',
        if (r.removed > 0) '${r.removed} removed',
        if (r.check case final c?) 'balance now ${rupees(c.newBalance)}',
      ].join(' · '),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final s = widget.statement;
    final banks = ref.watch(banksProvider).value ?? const <Bank>[];
    final cards = ref.watch(cardsProvider).value ?? const <CreditCard>[];
    final p = _plan;
    final df = DateFormat('d MMM yyyy');
    final items = <DropdownMenuItem<HolderRef>>[
      if (!s.isCard)
        for (final b in banks)
          DropdownMenuItem(value: (type: Holder.bank, id: b.id), child: Text(b.name)),
      if (s.isCard)
        for (final card in cards)
          DropdownMenuItem(
            value: (type: Holder.card, id: card.id),
            child: Text('${card.name} ••${card.last4}'),
          ),
    ];
    final adding = p == null ? 0 : p.missing.where((r) => !_skip.contains(r)).length;

    return Scaffold(
      appBar: AppBar(title: Text(s.isCard ? 'Card statement' : 'Bank statement')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        children: [
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.fileName, style: t.titleSmall, overflow: TextOverflow.ellipsis),
                Gaps.h4,
                Text(
                  [
                    if (s.lastFour != null) '••${s.lastFour}',
                    if (s.periodFrom != null && s.endDate != null)
                      '${df.format(s.periodFrom!)} – ${df.format(s.endDate!)}',
                    '${s.rows.length} transactions',
                  ].join(' · '),
                  style: t.bodySmall?.copyWith(color: c.muted),
                ),
                Gaps.h12,
                Row(
                  children: [
                    Expanded(child: _Fig('In', s.moneyIn, c.income)),
                    Expanded(child: _Fig('Out', s.moneyOut, c.expense)),
                    if (s.closingFigure != null)
                      Expanded(
                        child: _Fig(s.isCard ? 'Total due' : 'Closing', s.closingFigure!, null),
                      ),
                  ],
                ),
              ],
            ),
          ),
          Gaps.h12,
          DropdownButtonFormField<HolderRef>(
            key: ValueKey('${items.length}:${_holder?.id}'),
            initialValue: items.any((i) => i.value == _holder) ? _holder : null,
            isExpanded: true,
            items: items,
            decoration: InputDecoration(
              labelText: s.isCard ? 'Which card is this?' : 'Which account is this?',
            ),
            onChanged: (v) {
              setState(() => _holder = v);
              _load();
            },
          ),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                s.isCard ? 'Add this card in the Vault first.' : 'Add this bank in Wealth first.',
                style: t.bodySmall?.copyWith(color: c.expense),
              ),
            ),
          if (_holder != null && p == null)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (p != null) ...[
            Gaps.h16,
            Panel(
              onTap: () => setState(() => _showMatched = !_showMatched),
              child: Row(
                children: [
                  Icon(Icons.task_alt_rounded, color: c.income),
                  Gaps.w12,
                  Expanded(
                    child: Text('${p.matched.length} already in Hisab', style: t.titleSmall),
                  ),
                  Icon(_showMatched ? Icons.expand_less_rounded : Icons.expand_more_rounded),
                ],
              ),
            ),
            if (_showMatched)
              for (final (r, _) in p.matched) _RowTile(r: r),
            if (p.missing.isNotEmpty) ...[
              SectionTitle('${p.missing.length} new · will be added'),
              Panel(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    for (final r in p.missing)
                      CheckboxListTile(
                        value: !_skip.contains(r),
                        onChanged: (v) =>
                            setState(() => v == true ? _skip.remove(r) : _skip.add(r)),
                        title: Text(
                          StatementImporter.merchantOf(r),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          [
                            DateFormat('d MMM').format(r.date),
                            if (!r.sureOfDirection) 'check: in or out?',
                          ].join(' · '),
                          style: TextStyle(color: r.sureOfDirection ? null : c.warn),
                        ),
                        secondary: MoneyText(
                          r.credit ? r.amount : -r.amount,
                          plus: r.credit,
                          paiseDigits: false,
                          color: r.credit ? c.income : null,
                        ),
                      ),
                  ],
                ),
              ),
            ],
            if (p.extra.isNotEmpty) ...[
              SectionTitle('${p.extra.length} in Hisab, not on the statement'),
              Text(
                'Often a payment counted twice, or put on the wrong account. Tick any to delete. '
                'Ones an earlier statement import added are ticked already.',
                style: t.bodySmall?.copyWith(color: c.muted),
              ),
              Gaps.h8,
              Panel(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    for (final e in p.extra)
                      CheckboxListTile(
                        value: _remove.contains(e.id),
                        onChanged: (v) =>
                            setState(() => v == true ? _remove.add(e.id) : _remove.remove(e.id)),
                        title: Text(entryTitle(e), maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(DateFormat('d MMM').format(entryTime(e))),
                        secondary: MoneyText(e.amount, paiseDigits: false),
                      ),
                  ],
                ),
              ),
            ],
            Gaps.h16,
            Text(
              p.closing == null
                  ? 'This statement has no closing figure, so only the missing transactions are added.'
                  : 'After importing, the ${s.isCard ? 'card’s dues' : 'balance'} is set to '
                        '${rupees(p.closing!)} as of ${df.format(p.asOf)}, plus everything recorded since.',
              style: t.bodySmall?.copyWith(color: c.muted),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            onPressed: p == null || _busy ? null : _apply,
            icon: const Icon(Icons.download_done_rounded),
            label: Text(
              p == null
                  ? 'Choose the account'
                  : 'Add $adding${_remove.isEmpty ? '' : ', delete ${_remove.length}'} & update',
            ),
          ),
        ),
      ),
    );
  }
}

class _Fig extends StatelessWidget {
  const _Fig(this.label, this.paise, this.color);

  final String label;
  final int paise;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: t.labelMedium?.copyWith(color: HisabColors.of(context).muted)),
        MoneyText(paise, paiseDigits: false, style: t.titleMedium, color: color),
      ],
    );
  }
}

class _RowTile extends StatelessWidget {
  const _RowTile({required this.r});

  final StatementRow r;

  @override
  Widget build(BuildContext context) {
    final c = HisabColors.of(context);
    return ListTile(
      dense: true,
      title: Text(StatementImporter.merchantOf(r), maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(DateFormat('d MMM').format(r.date)),
      trailing: MoneyText(
        r.credit ? r.amount : -r.amount,
        plus: r.credit,
        paiseDigits: false,
        color: r.credit ? c.income : null,
      ),
    );
  }
}
