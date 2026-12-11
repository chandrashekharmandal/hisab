import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisab/data/apps.dart';
import 'package:hisab/data/categories.dart';
import 'package:hisab/data/database.dart';
import 'package:hisab/data/ledger.dart';
import 'package:hisab/sms/notification_parser.dart';
import 'package:hisab/sms/sms_parser_registry.dart';
import 'package:hisab/ui/wealth/wealth_screen.dart' show sipNextLabel;

void main() {
  test('apps are recognised from merchant names on payments', () {
    expect(detectApp('UPI/P2M/1234/SWIGGY INSTAMART')?.name, 'Swiggy Instamart');
    expect(detectApp('BUNDL TECHNOLOGIES PVT')?.name, 'Swiggy');
    expect(detectApp('KIRANAKART TECHNOLOGIES')?.name, 'Zepto');
    expect(detectApp('Blink Commerce Pvt Ltd')?.name, 'Blinkit');
    expect(detectApp('AMAZON NOW')?.name, 'Amazon Now');
    expect(detectApp('amazon pay india')?.name, 'Amazon');
    expect(detectApp('Flipkart Minutes')?.name, 'Flipkart Minutes');
    expect(detectApp('UBER INDIA SYSTEMS')?.name, 'Uber');
    expect(detectApp('Uberoi Electricals'), isNull);
    expect(detectApp('ROPPEN TRANSPORTATION')?.name, 'Rapido');
    expect(detectApp('BIGTREE ENTERTAINMENT')?.name, 'BookMyShow');
    expect(detectApp('PVR INOX LTD')?.name, 'PVR INOX');
    expect(detectApp('IRCTC eticket')?.name, 'IRCTC');
    expect(detectApp('MOTOROLA STORE'), isNull);
    expect(guessCategory('SWIGGY INSTAMART'), Category.groceries);
    expect(guessCategory('Swiggy'), Category.food);
    expect(guessCategory('Rapido bike'), Category.travel);
    expect(guessCategory('District by Zomato'), Category.entertainment);
    expect(guessCategory('Snapmint'), Category.shopping);
  });

  group('WhatsApp', () {
    final registry = SmsParserRegistry();
    final at = DateTime(2026, 11, 10, 20);
    const wa = 'NOTIF:com.whatsapp';

    test('app chats', () {
      final p = parseNotification(registry, wa, 'Swiggy\nYour order of ₹349 has been placed!', at);
      expect(p?.amount.paise, 34900);
      expect(p?.merchant, 'Swiggy');
      final q = parseNotification(registry, wa, 'Zepto\n₹212 paid successfully for order #A12', at);
      expect(q?.amount.paise, 21200);
      expect(q?.merchant, 'Zepto');
      expect(
        parseNotification(registry, wa, 'Swiggy\nGet 50% off on your next order!', at),
        isNull,
      );
    });

    test('bank chats use the bank parsers', () {
      final p = parseNotification(
        registry,
        wa,
        'Axis Bank\nINR 40.00 debited\nA/c no. XX0167\n10-11-26, 14:15:30\nUPI/P2M/631234567890/SWIGGY LIMITED',
        at,
      );
      expect(p?.lastFour, '0167');
      expect(p?.amount.paise, 4000);
    });
  });

  group('one payment, three sources', () {
    late AppDatabase db;
    late Ledger ledger;
    final registry = SmsParserRegistry();
    setUp(() {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase(NativeDatabase.memory());
      ledger = Ledger(db, clock: () => DateTime(2026, 11, 10, 12));
    });
    tearDown(() => db.close());

    CapturedSms cap(String sender, String body, DateTime at, {bool notif = true}) => CapturedSms(
      body: body,
      sender: sender,
      receivedAt: at,
      parsed: notif
          ? parseNotification(registry, sender, body, at)
          : registry.parse(sender, body, at),
    );

    test(
      'SMS + GPay + WhatsApp → counted once; two WhatsApp messages for one order → once',
      () async {
        final axis = await ledger.saveBank(
          name: 'Axis Bank',
          accountNumber: '900000000000167',
          balance: 100000,
        );
        Future<int> bal() async =>
            (await (db.select(db.banks)..where((t) => t.id.equals(axis))).getSingle()).balance;
        await ledger.captureSms(
          cap(
            'JX-AXISBK-S',
            'INR 349.00 debited\nA/c no. XX0167\n10-11-26, 20:01:00\nUPI/P2M/631234567890/SWIGGY LIMITED',
            DateTime(2026, 11, 10, 20, 1),
            notif: false,
          ),
        );
        expect(
          await ledger.captureSms(
            cap(
              'NOTIF:com.google.android.apps.nbu.paisa.user',
              'You paid ₹349.00 to Swiggy',
              DateTime(2026, 11, 10, 20, 1),
            ),
            source: 'notif',
          ),
          SmsOutcome.duplicate,
        );
        expect(
          await ledger.captureSms(
            cap(
              'NOTIF:com.whatsapp',
              'Swiggy\nYour order of ₹349 has been placed',
              DateTime(2026, 11, 10, 20, 2),
            ),
            source: 'wa',
          ),
          SmsOutcome.duplicate,
        );
        expect(
          await ledger.captureSms(
            cap(
              'NOTIF:com.whatsapp',
              'Swiggy\nOrder of ₹349 delivered. Enjoy!',
              DateTime(2026, 11, 10, 20, 30),
            ),
            source: 'wa',
          ),
          SmsOutcome.duplicate,
        );
        expect(await bal(), 100000 - 34900);
        final e = await db.select(db.entries).getSingle();
        expect(e.category, Category.food.id);
        expect(e.seenVia.split(','), [
          'sms:AXISBK',
          'notif:com.google.android.apps.nbu.paisa.user',
          'wa:swiggy',
        ]);
      },
    );
  });

  test('SIP next instalment label', () {
    final now = DateTime(2026, 11, 10);
    expect(sipNextLabel(2, paidThisMonth: true, now: now), 'paid · next instalment 2 Dec');
    expect(sipNextLabel(15, paidThisMonth: false, now: now), 'next instalment 15 Nov');
    expect(sipNextLabel(2, paidThisMonth: false, now: now), 'next instalment 2 Dec');
  });

  test('setting a passed SIP day on an existing fund does not re-add this month', () async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = AppDatabase(NativeDatabase.memory());
    final ledger = Ledger(db, clock: () => DateTime(2026, 11, 10, 12));
    final id = await ledger.saveFund(name: 'Gold', invested: 5199700, sip: 400000);
    await ledger.setSipDayForAll(2);
    expect(await ledger.runAutoSip(), 0);
    final f = await (db.select(db.funds)..where((t) => t.id.equals(id))).getSingle();
    expect(f.sipDay, 2);
    expect(f.invested, 5199700);
    await db.close();
  });
}
