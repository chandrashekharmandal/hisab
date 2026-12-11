import '../data/ledger.dart';
import 'notification_parser.dart';
import 'sms_channel.dart';
import 'sms_parser_registry.dart';
import 'statement_sms.dart';

class SmsSyncSummary {
  int read = 0;
  int applied = 0;
  int history = 0;
  int needsReview = 0;
  int duplicate = 0;
  int ignored = 0;

  /// Credit card statements remembered for "Update from statement".
  int statements = 0;

  void count(SmsOutcome o) {
    switch (o) {
      case SmsOutcome.applied:
        applied++;
      case SmsOutcome.history:
        history++;
      case SmsOutcome.needsReview:
        needsReview++;
      case SmsOutcome.duplicate:
        duplicate++;
      case SmsOutcome.ignored:
        ignored++;
    }
  }

  int get recorded => applied + history + needsReview;

  @override
  String toString() {
    if (read == 0) return 'No new bank SMS or payment notifications.';
    final parts = [
      if (applied > 0) '$applied applied',
      if (needsReview > 0) '$needsReview to review',
      if (history > 0) '$history added as history',
      if (statements > 0) '$statements card statement${statements == 1 ? '' : 's'}',
      if (duplicate > 0) '$duplicate already had',
      if (ignored > 0) '$ignored skipped (OTP, promo…)',
    ];
    return '$read message${read == 1 ? '' : 's'} read: ${parts.join(', ')}.';
  }
}

/// Auto-spend: the Android receiver queues bank SMS even while the app is
/// closed; this drains the queue, parses each message on the phone and
/// updates balances. Nothing leaves the device.
class SmsSync {
  SmsSync(this._channel, this._registry, this._ledger);

  final SmsChannel _channel;
  final SmsParserRegistry _registry;
  final Ledger _ledger;

  Future<SmsSyncSummary>? _running;

  Future<SmsSyncSummary> run() => _running ??= _run().whenComplete(() => _running = null);

  Future<SmsSyncSummary> _run() async {
    final summary = SmsSyncSummary();
    if (!SmsChannel.isSupported) return summary;
    // The queue holds both SMS and payment-app notifications.
    final raw = await _channel.drainQueue();
    raw.sort((a, b) => a.receivedAtMillis.compareTo(b.receivedAtMillis));
    for (final sms in raw) {
      summary.read++;
      final notif = NotificationApps.isNotification(sms.sender);
      if (!notif && await _statement(sms.sender, sms.body, sms.receivedAt)) {
        summary.statements++;
        continue;
      }
      final captured = CapturedSms(
        body: sms.body,
        sender: sms.sender,
        receivedAt: sms.receivedAt,
        parsed: notif
            ? parseNotification(_registry, sms.sender, sms.body, sms.receivedAt)
            : _registry.parse(sms.sender, sms.body, sms.receivedAt),
      );
      summary.count(
        await _ledger.captureSms(
          captured,
          source: !notif
              ? 'sms'
              : NotificationApps.isWhatsApp(sms.sender)
              ? 'wa'
              : NotificationApps.isShoppingApp(sms.sender)
              ? 'app'
              : 'notif',
          fallback:
              notif &&
                  !NotificationApps.isWhatsApp(sms.sender) &&
                  !NotificationApps.isShoppingApp(sms.sender)
              ? await defaultAccountFor(sms.sender)
              : null,
        ),
      );
    }
    return summary;
  }

  /// The account you chose for a payment app ("GPay → Axis Bank").
  Future<HolderRef?> defaultAccountFor(String sender) async {
    final v = await _ledger.pref('notifAccount.${NotificationApps.packageOf(sender)}');
    if (v == null) return null;
    final parts = v.split(':');
    final type = Holder.fromId(parts.first);
    final id = parts.length == 2 ? int.tryParse(parts[1]) : null;
    return type == null || id == null ? null : (type: type, id: id);
  }

  /// Reads the inbox for the last [days] days, then processes it. SMS older
  /// than a balance you typed become history and don't change it.
  Future<SmsSyncSummary> importPast(int days) async {
    await _channel.backfill(_ledger.now.subtract(Duration(days: days)));
    return run();
  }

  /// Reads the last [days] days of the SMS inbox again with the app engine:
  /// already-recorded payments get their app filled in (nothing is added
  /// twice), new ones are added as history.
  Future<SmsSyncSummary> rescanApps({int days = 180}) => importPast(days);

  Future<SmsSyncSummary> importPasted(List<CapturedSms> messages) async {
    final summary = SmsSyncSummary();
    for (final m in messages) {
      summary.read++;
      if (m.parsed == null && await _statement(m.sender, m.body, m.receivedAt)) {
        summary.statements++;
        continue;
      }
      summary.count(await _ledger.captureSms(m));
    }
    return summary;
  }

  /// A card statement SMS: remembered for the card it names, never a payment.
  Future<bool> _statement(String sender, String body, DateTime receivedAt) async {
    final s = StatementSmsParser.parse(body, receivedAt);
    return s != null && await _ledger.recordCardStatement(s, sender);
  }
}
