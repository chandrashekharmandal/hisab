import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisab/data/database.dart';
import 'package:hisab/data/ledger.dart';
import 'package:hisab/sms/notification_parser.dart';
import 'package:hisab/sms/sms_parser_registry.dart';

void main() {
  final registry = SmsParserRegistry();
  final at = DateTime(2026, 11, 10, 21, 33);
  const k811 = 'NOTIF:com.kotak811mobilebankingapp.instantsavingsupiscanandpayrecharge';
  const gmail = 'NOTIF:com.google.android.gm';
  const appText =
      '₹424.00 paid successfully\nAmount spent from credit card XX1234. Tap for details.';
  const mailText =
      'creditcardalerts@kotak.b.\nTransaction successful on your Kotak Credit Card x1234\n'
      'Click here for more details ‌ ‌ ‌\nTransaction Successful.\n'
      'INR 424 spent at UPI-K-123456789012-ZEP on 10/11/26\n'
      'at 09:33:17 PM using your Kotak Credit Card x1234.\n'
      'Your available credit limit is INR 57,128.66.\n'
      'Not you? Click here to block your card immediately or call 18602662666*\n'
      'Please do not reply as this is an automated mail service.';

  test('Kotak811 app notification and Kotak email alert parse', () {
    final a = parseNotification(registry, k811, appText, at);
    expect(a?.amount.paise, 42400);
    expect(a?.lastFour, '1234');
    final m = parseNotification(registry, gmail, mailText, at);
    expect(m?.amount.paise, 42400);
    expect(m?.lastFour, '1234');
    expect(m?.merchant, 'Zepto');
  });

  test('both together: one Zepto spend on the card', () async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = AppDatabase(NativeDatabase.memory());
    final ledger = Ledger(db, clock: () => DateTime(2026, 11, 10, 12));
    final card = await ledger.saveCard(
      name: 'Kotak League',
      issuer: 'Kotak Mahindra Bank',
      network: 'rupay',
      last4: '1234',
      creditLimit: 5900000,
      spent: 100000,
      expiry: '07/31',
    );
    CapturedSms cap(String sender, String body) => CapturedSms(
      body: body,
      sender: sender,
      receivedAt: at,
      parsed: parseNotification(registry, sender, body, at),
    );
    expect(await ledger.captureSms(cap(k811, appText), source: 'notif'), SmsOutcome.applied);
    expect(await ledger.captureSms(cap(gmail, mailText), source: 'notif'), SmsOutcome.duplicate);
    final e = await db.select(db.entries).getSingle();
    expect(e.app, 'zepto');
    expect(e.fromType, 'card');
    final c = await (db.select(db.creditCards)..where((t) => t.id.equals(card))).getSingle();
    expect(c.spent, 100000 + 42400);
    await db.close();
  });
}
