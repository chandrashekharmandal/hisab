import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisab/data/categories.dart';
import 'package:hisab/data/database.dart';
import 'package:hisab/data/ledger.dart';
import 'package:hisab/sms/notification_parser.dart';
import 'package:hisab/sms/sms_parser_registry.dart';

void main() {
  late AppDatabase db;
  late Ledger ledger;
  late int axis;
  late int kotak;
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
    kotak = await ledger.saveBank(name: 'Kotak', accountNumber: '9000007471', balance: 1000000);
  });
  tearDown(() => db.close());

  Future<int> bal(int id) async =>
      (await (db.select(db.banks)..where((t) => t.id.equals(id))).getSingle()).balance;
  Future<int> count() async => (await db.select(db.entries).get()).length;

  CapturedSms sms(String body, DateTime at, {String sender = 'JX-AXISBK-S'}) => CapturedSms(
    body: body,
    sender: sender,
    receivedAt: at,
    parsed: registry.parse(sender, body, at),
  );

  CapturedSms notif(String pkg, String body, DateTime at) => CapturedSms(
    body: body,
    sender: 'NOTIF:$pkg',
    receivedAt: at,
    parsed: parseNotification(registry, 'NOTIF:$pkg', body, at),
  );

  const axisSms =
      'INR 349.00 debited\nA/c no. XX0167\n10-11-26, 20:01:00\nUPI/P2M/631234567890/SWIGGY LIMITED';
  const gpay = 'com.google.android.apps.nbu.paisa.user';

  test('the inbox copy and a pasted copy of a captured SMS are not added again', () async {
    await ledger.captureSms(sms(axisSms, DateTime(2026, 11, 10, 20, 1, 3)));
    // "Import past SMS" sees the same text with a slightly different time.
    expect(
      await ledger.captureSms(sms(axisSms, DateTime(2026, 11, 10, 20, 1, 5, 400))),
      SmsOutcome.duplicate,
    );
    final pasted = parsePasted(axisSms, registry).single;
    expect(await ledger.captureSms(pasted), SmsOutcome.duplicate);
    expect(await count(), 1);
    expect(await bal(axis), 1000000 - 34900);
  });

  test('same UPI reference = same payment, even hours apart', () async {
    await ledger.captureSms(sms(axisSms, DateTime(2026, 11, 10, 20, 1)));
    expect(
      await ledger.captureSms(
        notif(
          gpay,
          'You paid ₹349.00 to Swiggy\nUPI transaction ID 631234567890',
          DateTime(2026, 11, 10, 23),
        ),
        source: 'notif',
      ),
      SmsOutcome.duplicate,
    );
    expect(await count(), 1);
  });

  test('two different apps notifying about one payment count once', () async {
    await ledger.captureSms(
      notif(gpay, 'You paid ₹349.00 to Swiggy', DateTime(2026, 11, 10, 20, 1)),
      source: 'notif',
      fallback: (type: Holder.bank, id: axis),
    );
    expect(
      await ledger.captureSms(
        notif('com.axis.mobile', axisSms, DateTime(2026, 11, 10, 20, 2)),
        source: 'notif',
      ),
      SmsOutcome.duplicate,
    );
    expect(await bal(axis), 1000000 - 34900);
  });

  test('a wrong default account does not block the match', () async {
    // GPay is set to Axis, but this payment went from Kotak.
    await ledger.captureSms(
      notif(gpay, 'You paid ₹500.00 to Zepto', DateTime(2026, 11, 10, 18)),
      source: 'notif',
      fallback: (type: Holder.bank, id: axis),
    );
    expect(
      await ledger.captureSms(
        sms(
          'Sent Rs.500.00 from Kotak Bank AC X7471 to zepto@ybl on 10-11-26.UPI Ref 412345678901',
          DateTime(2026, 11, 10, 18, 1),
          sender: 'AD-KOTAKB',
        ),
      ),
      SmsOutcome.duplicate,
    );
    expect(await count(), 1);
  });

  test('something you added yourself is confirmed by the SMS, not doubled', () async {
    await ledger.addEntry(
      kind: EntryKind.spend,
      amount: 34900,
      from: (type: Holder.bank, id: axis),
      category: Category.food,
      merchant: 'Swiggy dinner',
      at: DateTime(2026, 11, 10, 19),
    );
    expect(
      await ledger.captureSms(sms(axisSms, DateTime(2026, 11, 10, 20, 1))),
      SmsOutcome.duplicate,
    );
    expect(await bal(axis), 1000000 - 34900);
    expect(await count(), 1);
  });

  test('two real payments of the same amount from one bank both count', () async {
    await ledger.captureSms(
      sms(
        'INR 20.00 debited\nA/c no. XX0167\n10-11-26, 13:00:00\nUPI/P2M/111111111111/CHAI POINT',
        DateTime(2026, 11, 10, 13),
      ),
    );
    await ledger.captureSms(
      sms(
        'INR 20.00 debited\nA/c no. XX0167\n10-11-26, 13:10:00\nUPI/P2M/222222222222/CHAI POINT',
        DateTime(2026, 11, 10, 13, 10),
      ),
    );
    expect(await count(), 2);
    expect(await bal(axis), 1000000 - 4000);
  });

  test('auto SIP and the SIP debit SMS become one entry', () async {
    final fund = await ledger.saveFund(name: 'Nifty 50', invested: 100000, sip: 500000);
    final f = await (db.select(db.funds)..where((t) => t.id.equals(fund))).getSingle();
    await ledger.markSipPaid(f, at: DateTime(2026, 11, 10, 13));
    expect(
      await ledger.captureSms(
        sms(
          'Rs 5,000.00 debited from A/c XX0167 on 10-11-26 towards SIP NIFTY 50 INDEX FUND. Axis Bank',
          DateTime(2026, 11, 10, 14),
        ),
      ),
      anyOf(SmsOutcome.duplicate, SmsOutcome.applied),
    );
    final entries = await db.select(db.entries).get();
    expect(entries, hasLength(1));
    expect(await bal(axis), 1000000 - 500000);
  });

  test('duplicate finder and warning', () async {
    await ledger.addEntry(
      kind: EntryKind.spend,
      amount: 9900,
      from: (type: Holder.bank, id: kotak),
      category: Category.groceries,
      at: DateTime(2026, 11, 10, 10),
    );
    await ledger.addEntry(
      kind: EntryKind.spend,
      amount: 9900,
      from: (type: Holder.bank, id: kotak),
      category: Category.groceries,
      at: DateTime(2026, 11, 10, 10, 20),
    );
    final pairs = await ledger.suspectedDuplicates();
    expect(pairs, hasLength(1));
    await ledger.markNotDuplicate(pairs.single.$1, pairs.single.$2);
    expect(await ledger.suspectedDuplicates(), isEmpty);
    expect(
      await ledger.findSimilar(
        amount: 9900,
        debit: true,
        at: DateTime(2026, 11, 10, 14),
        holder: (type: Holder.bank, id: kotak),
      ),
      isNotNull,
    );
  });
}
