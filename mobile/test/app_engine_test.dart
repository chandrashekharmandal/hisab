import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisab/data/apps.dart';
import 'package:hisab/data/categories.dart';
import 'package:hisab/data/database.dart';
import 'package:hisab/data/ledger.dart';
import 'package:hisab/sms/notification_parser.dart';
import 'package:hisab/sms/sms_parser_registry.dart';

void main() {
  late AppDatabase db;
  late Ledger ledger;
  late int axis;
  final registry = SmsParserRegistry();

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    ledger = Ledger(db, clock: () => DateTime(2026, 11, 10, 12));
    axis = await ledger.saveBank(
      name: 'Axis Bank',
      accountNumber: '900000000000167',
      balance: 1000000,
    );
  });
  tearDown(() => db.close());

  Future<int> bal() async =>
      (await (db.select(db.banks)..where((t) => t.id.equals(axis))).getSingle()).balance;

  CapturedSms sms(String body, DateTime at) => CapturedSms(
    body: body,
    sender: 'JX-AXISBK-S',
    receivedAt: at,
    parsed: registry.parse('JX-AXISBK-S', body, at),
  );

  CapturedSms appNotif(String pkg, String body, DateTime at) => CapturedSms(
    body: body,
    sender: 'NOTIF:$pkg',
    receivedAt: at,
    parsed: parseNotification(registry, 'NOTIF:$pkg', body, at),
  );

  test('classifier: rules, merchant, full text, app package', () {
    expect(
      classifyApp(merchant: 'RAZORPAY SOFTWARE', text: 'Rs 499 debited for SWIGGY order')?.id,
      'swiggy',
    );
    expect(classifyApp(merchant: 'swiggy.rzp@icici')?.id, 'swiggy');
    expect(
      classifyApp(merchant: 'CASHFREE PAYMENTS', rules: {'cashfree payments': 'zepto'})?.id,
      'zepto',
    );
    expect(classifyApp(merchant: 'CASHFREE PAYMENTS', rules: {'cashfree payments': '-'}), isNull);
    expect(classifyApp(merchant: null, package: 'com.grofers.customerapp')?.id, 'blinkit');
    expect(merchantKey('BUNDL TECHNOLOGIES PVT LTD 1234'), 'bundl technologies pvt');
    expect(looksLikeOnlinePayment('razorpay@icici'), isTrue);
  });

  test('app order notification then bank SMS: one payment, balance moves once', () async {
    final order = appNotif(
      'com.zeptoconsumerapp',
      'Zepto\nYour order of ₹212 is confirmed and will arrive in 10 mins',
      DateTime(2026, 11, 10, 18),
    );
    expect(order.parsed?.amount.paise, 21200);
    expect(order.parsed?.merchant, 'Zepto');
    expect(await ledger.captureSms(order, source: 'app'), SmsOutcome.history);
    expect(await bal(), 1000000, reason: 'an order alone does not move money');
    var e = await db.select(db.entries).getSingle();
    expect(e.app, 'zepto');
    expect(e.category, Category.groceries.id);

    // A second message about the same order.
    expect(
      await ledger.captureSms(
        appNotif(
          'com.zeptoconsumerapp',
          'Zepto\nOrder total ₹212 · delivered',
          DateTime(2026, 11, 10, 18, 12),
        ),
        source: 'app',
      ),
      SmsOutcome.duplicate,
    );

    // The bank SMS (merchant hidden behind a gateway) becomes the payment.
    expect(
      await ledger.captureSms(
        sms(
          'INR 212.00 debited\nA/c no. XX0167\n10-11-26, 18:01:00\nUPI/P2M/631234567890/RAZORPAY SOFTWARE',
          DateTime(2026, 11, 10, 18, 1),
        ),
      ),
      SmsOutcome.duplicate,
    );
    expect(await bal(), 1000000 - 21200);
    e = await db.select(db.entries).getSingle();
    expect(e.applied, isTrue);
    expect(e.app, 'zepto');
    expect(e.fromId, axis);
  });

  test('tagging one payment teaches the merchant', () async {
    await ledger.captureSms(
      sms(
        'INR 349.00 debited\nA/c no. XX0167\n10-11-26, 13:00:00\nUPI/P2M/111111111111/CASHFREE PAYMENTS',
        DateTime(2026, 11, 10, 13),
      ),
    );
    await ledger.captureSms(
      sms(
        'INR 120.00 debited\nA/c no. XX0167\n10-11-26, 14:00:00\nUPI/P2M/222222222222/CASHFREE PAYMENTS',
        DateTime(2026, 11, 10, 14),
      ),
    );
    final first = (await db.select(db.entries).get()).first;
    expect(first.app, isNull);
    expect(await ledger.setEntryApp(first, 'ownly'), 1);
    expect((await db.select(db.entries).get()).every((e) => e.app == 'ownly'), isTrue);
    await ledger.captureSms(
      sms(
        'INR 99.00 debited\nA/c no. XX0167\n10-11-26, 15:00:00\nUPI/P2M/333333333333/CASHFREE PAYMENTS',
        DateTime(2026, 11, 10, 15),
      ),
    );
    final last = (await db.select(db.entries).get()).last;
    expect(last.app, 'ownly');
  });

  test('re-scanning a known SMS fills in the app without adding it again', () async {
    // Recorded earlier with the app unknown (as before this engine).
    const body =
        'INR 499.00 debited\nA/c no. XX0167\n10-11-26, 16:00:00\nUPI/P2M/444444444444/PAYU PAYMENTS\nMyntra order';
    final s = sms(body, DateTime(2026, 11, 10, 16));
    await ledger.captureSms(s);
    final e0 = await db.select(db.entries).getSingle();
    await (db.update(db.entries)..where((t) => t.id.equals(e0.id))).write(
      const EntriesCompanion(app: Value(null), msgHash: Value(null)),
    );
    expect(
      await ledger.captureSms(sms(body, DateTime(2026, 11, 10, 16, 0, 2))),
      SmsOutcome.duplicate,
    );
    final e = await db.select(db.entries).getSingle();
    expect(e.app, 'myntra');
    expect(await bal(), 1000000 - 49900);
  });
}
