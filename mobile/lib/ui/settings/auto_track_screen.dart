import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/database.dart';
import '../../data/ledger.dart';
import '../../data/providers.dart';
import '../../sms/notification_parser.dart';
import '../../sms/sms_channel.dart';
import '../widgets.dart';

final smsAccessProvider = FutureProvider<bool>(
  (ref) => ref.watch(smsChannelProvider).hasPermission(),
);

final notificationAccessProvider = FutureProvider<bool>(
  (ref) => ref.watch(smsChannelProvider).hasNotificationAccess(),
);

/// Turn on bank-SMS reading and payment-notification reading, and pick the
/// account each payment app pays from.
class AutoTrackScreen extends ConsumerStatefulWidget {
  const AutoTrackScreen({super.key});

  @override
  ConsumerState<AutoTrackScreen> createState() => _AutoTrackScreenState();
}

class _AutoTrackScreenState extends ConsumerState<AutoTrackScreen> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Coming back from Android settings.
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(smsAccessProvider);
      ref.invalidate(notificationAccessProvider);
    }
  }

  Future<void> _pickAccount(String pkg) async {
    final banks = ref.read(banksProvider).value ?? const <Bank>[];
    final cards = ref.read(cardsProvider).value ?? const <CreditCard>[];
    final key = 'notifAccount.$pkg';
    final picked = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: Text('${NotificationApps.names[pkg]} pays from'),
              subtitle: const Text(
                'Used when its notification doesn’t name the account. Leave as “Ask me” to pick '
                'each time in Needs review.',
              ),
            ),
            ListTile(
              leading: const Icon(Icons.help_outline_rounded),
              title: const Text('Ask me'),
              onTap: () => Navigator.pop(ctx, ''),
            ),
            for (final b in banks)
              ListTile(
                leading: BankAvatar(b.name, size: 32),
                title: Text(b.name),
                onTap: () => Navigator.pop(ctx, '${Holder.bank.id}:${b.id}'),
              ),
            for (final c in cards)
              ListTile(
                leading: const Icon(Icons.credit_card_rounded),
                title: Text('${c.name} ••${c.last4}'),
                onTap: () => Navigator.pop(ctx, '${Holder.card.id}:${c.id}'),
              ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    await ref.read(ledgerProvider).setPref(key, picked);
  }

  String _accountLabel(String? v, List<Bank> banks, List<CreditCard> cards) {
    if (v == null || v.isEmpty) return 'Ask me';
    final parts = v.split(':');
    final id = parts.length == 2 ? int.tryParse(parts[1]) : null;
    if (parts.first == Holder.bank.id) {
      return banks.where((b) => b.id == id).firstOrNull?.name ?? 'Ask me';
    }
    final c = cards.where((x) => x.id == id).firstOrNull;
    return c == null ? 'Ask me' : '${c.name} ••${c.last4}';
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = HisabColors.of(context);
    final sms = ref.watch(smsAccessProvider).value ?? false;
    final notif = ref.watch(notificationAccessProvider).value ?? false;
    final banks = ref.watch(banksProvider).value ?? const <Bank>[];
    final cards = ref.watch(cardsProvider).value ?? const <CreditCard>[];
    final channel = ref.read(smsChannelProvider);

    Widget step({
      required IconData icon,
      required String title,
      required String body,
      required bool on,
      required String action,
      required VoidCallback onTap,
    }) => Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBubble(icon, color: on ? c.income : Theme.of(context).colorScheme.primary),
              Gaps.w12,
              Expanded(child: Text(title, style: t.titleSmall)),
              if (on)
                Chip(
                  visualDensity: VisualDensity.compact,
                  avatar: Icon(Icons.check_rounded, size: 16, color: c.income),
                  label: const Text('On'),
                ),
            ],
          ),
          Gaps.h8,
          Text(body, style: t.bodySmall?.copyWith(color: c.muted)),
          if (!on) ...[
            Gaps.h12,
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 42)),
              onPressed: onTap,
              child: Text(action),
            ),
          ],
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Auto-tracking')),
      body: !SmsChannel.isSupported
          ? const Center(
              child: EmptyHint(
                icon: Icons.phone_android_rounded,
                title: 'Android only',
                message: 'Use “Paste bank SMS” on this device.',
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
              children: [
                Text(
                  'Hisab records payments by itself from two places. Turn on both: some payments '
                  'only send an SMS, others only an app notification. When both arrive for the '
                  'same payment it is counted once.',
                  style: t.bodyMedium,
                ),
                Gaps.h16,
                step(
                  icon: Icons.sms_rounded,
                  title: '1 · Bank SMS',
                  body:
                      'Debits and credits from your banks and cards. Works even when Hisab is '
                      'closed; SMS are parsed on this phone and never stored.',
                  on: sms,
                  action: 'Allow SMS',
                  onTap: () async {
                    await channel.requestPermission();
                    ref.invalidate(smsAccessProvider);
                  },
                ),
                Gaps.h12,
                step(
                  icon: Icons.notifications_active_rounded,
                  title: '2 · Payment app notifications',
                  body:
                      'Google Pay, PhonePe, Paytm, CRED, BHIM, Amazon Pay, your bank apps and '
                      'WhatsApp. Only notifications that look like a payment are kept.\n\n'
                      'WhatsApp: only chats named after a bank or a shopping/food/travel app '
                      '(Swiggy, Zepto, Amazon, IRCTC…) are read. Personal and group chats are '
                      'ignored and never stored.\n\n'
                      'On the next screen, find Hisab and switch it on. If Android says '
                      '“Restricted setting”, open Settings → Apps → Hisab → ⋮ (top right) → '
                      '“Allow restricted settings”, then try again.',
                  on: notif,
                  action: 'Allow notification access',
                  onTap: channel.openNotificationAccess,
                ),
                Gaps.h20,
                SectionTitle(
                  'Payment apps → account',
                  trailing: Text('optional', style: t.bodySmall?.copyWith(color: c.muted)),
                ),
                Text(
                  'Payment-app notifications usually don’t say which bank was used. Pick the '
                  'account each app pays from so those payments land on it straight away.',
                  style: t.bodySmall?.copyWith(color: c.muted),
                ),
                Gaps.h8,
                Panel(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      for (final pkg in NotificationApps.paymentApps)
                        ListTile(
                          dense: true,
                          title: Text(NotificationApps.names[pkg]!),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _accountLabel(
                                  ref.watch(prefProvider('notifAccount.$pkg')).value,
                                  banks,
                                  cards,
                                ),
                                style: t.labelLarge,
                              ),
                              const Icon(Icons.chevron_right_rounded),
                            ],
                          ),
                          onTap: () => _pickAccount(pkg),
                        ),
                    ],
                  ),
                ),
                Gaps.h16,
                OutlinedButton.icon(
                  onPressed: () async {
                    final s = await ref.read(smsSyncProvider).run();
                    if (context.mounted) showSnack(context, s.toString());
                  },
                  icon: const Icon(Icons.sync_rounded),
                  label: const Text('Check for new payments now'),
                ),
              ],
            ),
    );
  }
}
