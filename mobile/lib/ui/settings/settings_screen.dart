import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/providers.dart';
import '../../data/reset.dart';
import '../../sms/sms_channel.dart';
import '../lock.dart';
import '../vault/restore_balances.dart';
import '../vault/statement_import_screen.dart';
import '../vault/statement_screen.dart';
import '../vault/vault_screen.dart';
import '../widgets.dart';
import 'auto_track_screen.dart';
import 'duplicates_screen.dart';
import 'paste_sms_screen.dart';
import 'review_screen.dart';

final _canUndoProvider = FutureProvider<bool>((ref) => canUndoStartOver());

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _busy = false;

  Future<void> _run(Future<String?> Function() task) async {
    setState(() => _busy = true);
    try {
      final msg = await task();
      if (mounted && msg != null) showSnack(context, msg);
    } on FormatException catch (e) {
      if (mounted) showSnack(context, e.message);
    } on Object catch (e) {
      if (mounted) showSnack(context, 'Something went wrong: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importPast() async {
    final days = await showModalBottomSheet<int>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text('Import past bank SMS'),
              subtitle: Text(
                'Older SMS are added to Activity as history and don’t change the balances you '
                'entered.',
              ),
            ),
            for (final d in const [7, 30, 90, 180])
              ListTile(
                leading: const Icon(Icons.history_rounded),
                title: Text('Last $d days'),
                onTap: () => Navigator.pop(ctx, d),
              ),
          ],
        ),
      ),
    );
    if (days == null) return;
    await _run(() async => (await ref.read(smsSyncProvider).importPast(days)).toString());
  }

  Future<void> _export() async {
    var withSecrets = false;
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Export backup'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Saves a JSON file with your accounts, cards, investments and activity. Keep it '
                'somewhere private.',
              ),
              Gaps.h12,
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: withSecrets,
                onChanged: (v) => set(() => withSecrets = v ?? false),
                title: const Text('Include full card numbers & CVV'),
                subtitle: const Text('Anyone with the file can read them'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Export')),
          ],
        ),
      ),
    );
    if (go != true || !mounted) return;
    if (withSecrets &&
        !await verifyUser(context, ref, 'Export card details', grace: Duration.zero)) {
      return;
    }
    await _run(() async {
      final json = await ref.read(backupProvider).export(includeSecrets: withSecrets);
      final name = 'hisab-backup-${DateFormat('yyyy-MM-dd').format(DateTime.now())}.json';
      final uri = await FilePicker.saveFile(
        fileName: name,
        bytes: Uint8List.fromList(utf8.encode(json)),
        mimeType: 'application/json',
      );
      return uri == null ? null : 'Backup saved';
    });
  }

  Future<void> _restore() async {
    final file = await FilePicker.pickFile(type: FileType.any);
    if (file == null || !mounted) return;
    final ok = await confirm(
      context,
      title: 'Replace everything?',
      message:
          'All accounts, cards, investments and activity on this phone will be replaced by '
          'the backup “${file.name}”.',
      action: 'Restore',
    );
    if (!ok) return;
    await _run(() async {
      final text = utf8.decode(await file.readAsBytes());
      return (await ref.read(backupProvider).restore(text)).toString();
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final lockOn = ref.watch(appLockProvider);
    final hidden = ref.watch(hideAmountsProvider);
    final smsOn = ref.watch(smsAccessProvider).value ?? false;
    final notifOn = ref.watch(notificationAccessProvider).value ?? false;
    final review = ref.watch(reviewProvider).value?.length ?? 0;
    final ledger = ref.read(ledgerProvider);

    Widget group(String title, List<Widget> children) => Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
            child: Text(title, style: t.labelLarge?.copyWith(color: c.muted)),
          ),
          Panel(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: children),
          ),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        bottom: _busy
            ? const PreferredSize(
                preferredSize: Size.fromHeight(3),
                child: LinearProgressIndicator(minHeight: 3),
              )
            : null,
      ),
      body: AbsorbPointer(
        absorbing: _busy,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
          children: [
            group('AUTO-TRACKING', [
              if (SmsChannel.isSupported) ...[
                ListTile(
                  leading: Icon(
                    smsOn && notifOn ? Icons.bolt_rounded : Icons.bolt_outlined,
                    color: smsOn && notifOn ? c.income : null,
                  ),
                  title: const Text('Auto-tracking setup'),
                  subtitle: Text(
                    '${smsOn ? '✓' : '○'} Bank SMS   ${notifOn ? '✓' : '○'} Payment app notifications',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () =>
                      Navigator.of(context)
                          .push(MaterialPageRoute<void>(builder: (_) => const AutoTrackScreen())),
                ),
                ListTile(
                  leading: const Icon(Icons.timer_rounded),
                  title: const Text('Auto-refresh'),
                  subtitle: Text(
                    ref.watch(autoRefreshMinutesProvider) == 0
                        ? 'Off · new messages still update the app instantly while it is open'
                        : 'Every ${ref.watch(autoRefreshMinutesProvider)} min while the app is open, '
                              'plus instantly when a message arrives',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () async {
                    final picked = await showModalBottomSheet<int>(
                      context: context,
                      builder: (ctx) => SafeArea(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const ListTile(title: Text('Check for new payments every')),
                            for (final m in const [1, 5, 15, 30, 60, 0])
                              ListTile(
                                title: Text(
                                  m == 0
                                      ? 'Off'
                                      : m == 60
                                      ? '1 hour'
                                      : '$m minute${m == 1 ? '' : 's'}',
                                ),
                                trailing: ref.read(autoRefreshMinutesProvider) == m
                                    ? const Icon(Icons.check_rounded)
                                    : null,
                                onTap: () => Navigator.pop(ctx, m),
                              ),
                          ],
                        ),
                      ),
                    );
                    if (picked != null) await ledger.setPref('autoRefreshMin', '$picked');
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.sync_rounded),
                  title: const Text('Check for new payments now'),
                  onTap: () => _run(() async => (await ref.read(smsSyncProvider).run()).toString()),
                ),
                if (smsOn)
                  ListTile(
                    leading: const Icon(Icons.history_rounded),
                    title: const Text('Import past SMS'),
                    onTap: _importPast,
                  ),
                if (smsOn)
                  ListTile(
                    leading: const Icon(Icons.manage_search_rounded),
                    title: const Text('Re-scan SMS for app spends'),
                    subtitle: const Text('Fills in Swiggy, Zepto, Amazon… on past payments'),
                    onTap: () =>
                        _run(() async => (await ref.read(smsSyncProvider).rescanApps()).toString()),
                  ),
              ],
              ListTile(
                leading: const Icon(Icons.sms_rounded),
                title: const Text('Paste bank SMS'),
                onTap: () =>
                    Navigator.of(context)
                        .push(MaterialPageRoute<void>(builder: (_) => const PasteSmsScreen())),
              ),
              ListTile(
                leading: const Icon(Icons.content_copy_rounded),
                title: const Text('Find duplicate payments'),
                trailing: (ref.watch(duplicatesProvider).value?.length ?? 0) == 0
                    ? null
                    : Badge(label: Text('${ref.watch(duplicatesProvider).value!.length}')),
                onTap: () =>
                    Navigator.of(context)
                        .push(MaterialPageRoute<void>(builder: (_) => const DuplicatesScreen())),
              ),
              ListTile(
                leading: const Icon(Icons.mark_email_unread_rounded),
                title: const Text('Needs review'),
                trailing: review == 0 ? null : Badge(label: Text('$review')),
                onTap: () =>
                    Navigator.of(context)
                        .push(MaterialPageRoute<void>(builder: (_) => const ReviewScreen())),
              ),
              ListTile(
                leading: const Icon(Icons.autorenew_rounded),
                title: const Text('Add due SIPs now'),
                subtitle: const Text('Runs automatically every time you open the app'),
                onTap: () => _run(() async {
                  final n = await ledger.runAutoSip();
                  return n == 0 ? 'No SIPs due' : 'Added $n SIP${n == 1 ? '' : 's'}';
                }),
              ),
            ]),
            group('PRIVACY', [
              SwitchListTile(
                secondary: const Icon(Icons.fingerprint_rounded),
                title: const Text('Lock with fingerprint / screen lock'),
                subtitle: const Text('On opening the app and after a minute away'),
                value: lockOn,
                onChanged: (v) async {
                  if (!v &&
                      !await verifyUser(context, ref, 'Turn off app lock', grace: Duration.zero)) {
                    return;
                  }
                  await ledger.setPref('appLock', v ? 'on' : 'off');
                },
              ),
              SwitchListTile(
                secondary: const Icon(Icons.visibility_off_rounded),
                title: const Text('Hide amounts'),
                subtitle: const Text('Show ₹ •••• until you tap the eye on Home'),
                value: hidden,
                onChanged: (v) => ledger.setPref('hideAmounts', v ? 'on' : 'off'),
              ),
            ]),
            group('BACKUP', [
              ListTile(
                leading: const Icon(Icons.upload_file_rounded),
                title: const Text('Export backup'),
                subtitle: const Text('Your data lives only on this phone, so keep a copy'),
                onTap: _export,
              ),
              ListTile(
                leading: const Icon(Icons.restore_rounded),
                title: const Text('Restore from backup'),
                onTap: _restore,
              ),
              ListTile(
                leading: const Icon(Icons.restart_alt_rounded),
                title: const Text('Start over with my starting data'),
                subtitle: const Text('Clears activity, split and loans; a copy is kept to undo'),
                onTap: () async {
                  final ok = await confirm(
                    context,
                    title: 'Start over?',
                    message:
                        'Banks, cards, funds and stocks go back to your starting data and '
                        'all activity, split bills and loans are cleared. Card numbers stay. '
                        'You can undo this from Settings.',
                    action: 'Start over',
                  );
                  if (!ok) return;
                  await _run(() async {
                    final done = await startOver(
                      ref.read(ledgerProvider),
                      ref.read(backupProvider),
                    );
                    ref.invalidate(_canUndoProvider);
                    return done ? 'Started over' : 'No starting data in this build';
                  });
                },
              ),
              if (ref.watch(_canUndoProvider).value ?? false)
                ListTile(
                  leading: const Icon(Icons.undo_rounded),
                  title: const Text('Undo start over'),
                  subtitle: const Text('Bring back what was there before'),
                  onTap: () async {
                    final ok = await confirm(
                      context,
                      title: 'Undo start over?',
                      message:
                          'Everything goes back to how it was before the last start over. '
                          'Anything added since is replaced.',
                      action: 'Undo',
                      destructive: false,
                    );
                    if (!ok) return;
                    await _run(() async {
                      final done = await undoStartOver(
                        ref.read(ledgerProvider),
                        ref.read(backupProvider),
                      );
                      ref.invalidate(_canUndoProvider);
                      return done ? 'Restored' : 'Nothing to undo';
                    });
                  },
                ),
              ListTile(
                leading: const Icon(Icons.receipt_long_rounded),
                title: const Text('Update from last month’s statement'),
                subtitle: const Text('Set a bank or card from its statement balance'),
                onTap: () =>
                    Navigator.of(context)
                        .push(MaterialPageRoute<void>(builder: (_) => const StatementScreen())),
              ),
              ListTile(
                leading: const Icon(Icons.password_rounded),
                title: const Text('Statement PDF password'),
                subtitle: const Text('Saved once, used for every statement'),
                onTap: () => editStatementPassword(context, ref),
              ),
              ListTile(
                leading: const Icon(Icons.account_balance_rounded),
                title: const Text('Restore starting bank balances'),
                subtitle: const Text('Put banks back to the amounts you started with'),
                onTap: () => restoreStartingBalances(context, ref),
              ),
              ListTile(
                leading: const Icon(Icons.credit_card_rounded),
                title: const Text('Import card numbers & CVV'),
                subtitle: const Text(
                  'Only fills in card details from a file; nothing else changes',
                ),
                onTap: () => importCardSecretsFromFile(context, ref),
              ),
            ]),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  Icon(Icons.wifi_off_rounded, size: 18, color: c.muted),
                  Gaps.w8,
                  Expanded(
                    child: Text(
                      'Hisab works fully offline. It has no server, no login and no internet '
                      'permission: nothing you enter leaves this phone.',
                      style: t.bodySmall?.copyWith(color: c.muted),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
