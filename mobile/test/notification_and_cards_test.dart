import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisab/data/card_paste.dart';
import 'package:hisab/data/database.dart';
import 'package:hisab/data/ledger.dart';
import 'package:hisab/sms/notification_parser.dart';
import 'package:hisab/sms/sms_parser_registry.dart';
import 'package:hisab/sms/tx_enums.dart';

const gpay = 'NOTIF:com.google.android.apps.nbu.paisa.user';
const phonepe = 'NOTIF:com.phonepe.app';

void main() {
  late AppDatabase db;
  late Ledger ledger;
  final registry = SmsParserRegistry();
  var clock = DateTime(2026, 11, 10, 12);

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    clock = DateTime(2026, 11, 10, 12);
    ledger = Ledger(db, clock: () => clock);
  });
  tearDown(() => db.close());

  Future<Bank> bank(int id) => (db.select(db.banks)..where((t) => t.id.equals(id))).getSingle();

  CapturedSms notif(String sender, String body, DateTime at) => CapturedSms(
    body: body,
    sender: sender,
    receivedAt: at,
    parsed: parseNotification(registry, sender, body, at),
  );

  CapturedSms sms(String sender, String body, DateTime at) => CapturedSms(
    body: body,
    sender: sender,
    receivedAt: at,
    parsed: registry.parse(sender, body, at),
  );

  group('payment app notifications', () {
    final at = DateTime(2026, 11, 10, 14);

    test('UPI app layouts', () {
      final a = parseNotification(
        registry,
        gpay,
        'You paid ₹250.00 to Zomato\nTap to see details',
        at,
      );
      expect(a?.amount.paise, 25000);
      expect(a?.direction, TxDirection.debit);
      expect(a?.merchant, 'Zomato');

      final b = parseNotification(registry, phonepe, 'Paid ₹1,200 to Rahul Sharma\nvia UPI', at);
      expect(b?.amount.paise, 120000);
      expect(b?.merchant, 'Rahul Sharma');

      final c = parseNotification(registry, gpay, '₹500 received from Priya', at);
      expect(c?.direction, TxDirection.credit);
      expect(c?.merchant, 'Priya');

      final d = parseNotification(registry, gpay, 'Amit paid you ₹300', at);
      expect(d?.direction, TxDirection.credit);
      expect(d?.amount.paise, 30000);
    });

    test('requests, failures and offers are ignored', () {
      expect(parseNotification(registry, gpay, 'Rahul has requested ₹500', at), isNull);
      expect(parseNotification(registry, phonepe, 'Payment of ₹200 to X failed', at), isNull);
      expect(
        parseNotification(registry, gpay, 'Get flat ₹100 cashback on your next bill', at),
        isNull,
      );
    });

    test('a bank-app notification with the SMS text uses the bank parser', () {
      final p = parseNotification(
        registry,
        'NOTIF:com.axis.mobile',
        'INR 40.00 debited\nA/c no. XX0167\n10-11-26, 14:15:30\nUPI/P2M/631234567890/SWIGGY LIMITED',
        at,
      );
      expect(p?.lastFour, '0167');
      expect(p?.amount.paise, 4000);
    });
  });

  group('SMS + notification for the same payment', () {
    late int axis;
    setUp(() async {
      axis = await ledger.saveBank(
        name: 'Axis Bank',
        accountNumber: '900000000000167',
        balance: 887300,
      );
    });

    const axisSms =
        'INR 40.00 debited\nA/c no. XX0167\n10-11-26, 14:15:30\nUPI/P2M/631234567890/SWIGGY LIMITED\nAxis Bank';

    test('SMS first, then notification → counted once', () async {
      expect(
        await ledger.captureSms(sms('JX-AXISBK-S', axisSms, DateTime(2026, 11, 10, 14, 15))),
        SmsOutcome.applied,
      );
      expect(
        await ledger.captureSms(
          notif(gpay, 'You paid ₹40.00 to Swiggy', DateTime(2026, 11, 10, 14, 16)),
          source: 'notif',
        ),
        SmsOutcome.duplicate,
      );
      expect((await bank(axis)).balance, 887300 - 4000);
      final entries = await db.select(db.entries).get();
      expect(entries, hasLength(1));
      expect(entries.single.twinned, isTrue);
    });

    test('notification first (no account) → SMS fills in the account, counted once', () async {
      expect(
        await ledger.captureSms(
          notif(gpay, 'You paid ₹40.00 to Swiggy', DateTime(2026, 11, 10, 14, 14)),
          source: 'notif',
        ),
        SmsOutcome.needsReview,
      );
      expect(
        await ledger.captureSms(sms('JX-AXISBK-S', axisSms, DateTime(2026, 11, 10, 14, 15))),
        SmsOutcome.duplicate,
      );
      expect((await bank(axis)).balance, 887300 - 4000);
      expect(await ledger.watchReview().first, isEmpty);
    });

    test('a default account for the app is used when the notification names none', () async {
      expect(
        await ledger.captureSms(
          notif(phonepe, 'Paid ₹99 to Blinkit', DateTime(2026, 11, 10, 15)),
          source: 'notif',
          fallback: (type: Holder.bank, id: axis),
        ),
        SmsOutcome.applied,
      );
      expect((await bank(axis)).balance, 887300 - 9900);
    });

    test('two real payments of the same amount from one source both count', () async {
      await ledger.captureSms(
        notif(gpay, 'You paid ₹20.00 to Chai Point', DateTime(2026, 11, 10, 15)),
        source: 'notif',
        fallback: (type: Holder.bank, id: axis),
      );
      await ledger.captureSms(
        notif(gpay, 'You paid ₹20.00 to Chai Point', DateTime(2026, 11, 10, 15, 20)),
        source: 'notif',
        fallback: (type: Holder.bank, id: axis),
      );
      expect((await bank(axis)).balance, 887300 - 4000);
    });
  });

  test('pasted card table is matched by last 4 digits', () async {
    // Standard test card numbers, laid out like a notes/spreadsheet table.
    await ledger.saveCard(
      name: 'Test Visa',
      issuer: 'HDFC Bank',
      network: 'visa',
      last4: '1111',
      creditLimit: 0,
      spent: 0,
      expiry: '',
    );
    await ledger.saveCard(
      name: 'Test Amex',
      issuer: 'Axis Bank',
      network: 'amex',
      last4: '0005',
      creditLimit: 0,
      spent: 0,
      expiry: '06/31',
    );
    final cards = await ledger.cards();
    const text = '''
credit card details
Credit cards    card no.    card limit    current spends    valid    cvv
Test visa    4111111111111111    38000    2881    09/33    529
Test amex    378282246310005    98000    1039    06/31    1962
Other    5555555555554444    10000    0    01/30    111
''';
    final found = parseCardText(text, cards);
    expect(found, hasLength(3));
    expect(found[0].card?.name, 'Test Visa');
    expect(found[0].expiry, '09/33');
    expect(found[0].cvv, '529');
    expect(found[1].card?.name, 'Test Amex');
    expect(found[1].number, '378282246310005');
    expect(found[1].cvv, '1962');
    expect(found[2].card, isNull);
    // Spaced numbers and 4-digit years work too.
    final spaced = parseCardText('Visa: 4111 1111 1111 1111 exp 09/2033 cvv 529', cards);
    expect(spaced.single.expiry, '09/33');
    expect(spaced.single.cvv, '529');
  });
}
