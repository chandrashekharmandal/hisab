import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisab/core/util/dates.dart';
import 'package:hisab/data/categories.dart';
import 'package:hisab/data/database.dart';
import 'package:hisab/data/ledger.dart';
import 'package:hisab/data/report.dart';
import 'package:hisab/statement/statement_import.dart';
import 'package:hisab/statement/statement_parser.dart';

// Every account number and amount here is made up.
const bankPdf = '''
HDFC BANK LTD
Account No : 50100012345678
Statement From : 01/11/2026 To : 30/11/2026
Opening Balance 25,000.00
Date Narration Chq./Ref.No. Value Dt Withdrawal Amt. Deposit Amt. Closing Balance
02/11/26 UPI-SWIGGY-SWIGGY@ICICI-631234567890 0000631234567890 02/11/26 450.00 24,550.00
03/11/26 NEFT CR-ACME TECHNOLOGIES PVT LTD-SALARY NOV 0000N312345678 03/11/26 85,000.00 1,09,550.00
05/11/26 ATW-512345XXXXXX1234-S1ANBG01-BANGALORE 0000000512 05/11/26 2,000.00 1,07,550.00
20/11/26 IB BILLPAY DR-HDFCCC-4321XXXXXXXX9876 000000 20/11/26 10,000.00 97,550.00
28/11/26 SIP ZERODHA BROKING MF 000000 28/11/26 5,000.00 92,550.00
Closing Balance 92,550.00
''';

void main() {
  late AppDatabase db;
  late Ledger ledger;
  late StatementImporter importer;
  var clock = DateTime(2026, 12, 7, 12);

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    clock = DateTime(2026, 12, 7, 12);
    ledger = Ledger(db, clock: () => clock);
    importer = StatementImporter(ledger);
  });
  tearDown(() => db.close());

  Future<Bank> bank(int id) => (db.select(db.banks)..where((t) => t.id.equals(id))).getSingle();
  Future<List<Entry>> entries() => db.select(db.entries).get();

  test('bank PDF: matches, adds the rest, flags extras and sets the balance', () async {
    final hdfc = await ledger.saveBank(
      name: 'HDFC Bank',
      accountNumber: '50100012345678',
      balance: 1,
    );
    final h = (type: Holder.bank, id: hdfc);
    // Already recorded from SMS: the Swiggy payment (a day off) and the salary.
    await ledger.addEntry(
      kind: EntryKind.spend,
      amount: 45000,
      from: h,
      category: Category.food,
      merchant: 'Swiggy',
      at: DateTime(2026, 11, 3, 9),
      source: 'sms',
    );
    await ledger.addEntry(
      kind: EntryKind.income,
      amount: 8500000,
      to: h,
      category: Category.salary,
      at: DateTime(2026, 11, 3, 10),
      source: 'sms',
    );
    // Counted twice by mistake.
    final dupe = await ledger.addEntry(
      kind: EntryKind.spend,
      amount: 45000,
      from: h,
      category: Category.food,
      merchant: 'Swiggy',
      at: DateTime(2026, 11, 4, 20),
      source: 'notif',
    );
    // After the statement: must stay on top of the closing balance.
    await ledger.addEntry(
      kind: EntryKind.spend,
      amount: 30000,
      from: h,
      category: Category.food,
      at: DateTime(2026, 12, 2),
    );

    final s = StatementParser.parse(bankPdf.split('\n'));
    expect(await importer.guessHolder(s), h);
    final plan = await importer.plan(s, h);
    expect(plan.matched.length, 2);
    expect(plan.missing.length, 3);
    expect(plan.extra.single.id, dupe);
    expect(plan.closing, 9255000);
    expect(plan.asOf, DateTime(2026, 11, 30, 23, 59, 59, 999));

    final r = await importer.apply(plan, remove: {dupe});
    expect(r.added, 3);
    expect(r.removed, 1);
    expect((await bank(hdfc)).balance, 9255000 - 30000);

    final added = (await entries()).where((e) => e.source == 'statement').toList();
    expect(added.length, 3);
    final atm = added.firstWhere((e) => e.amount == 200000);
    expect(atm.category, Category.cash.id);
    final bill = added.firstWhere((e) => e.amount == 1000000);
    expect(bill.kind, EntryKind.cardBill.id);
    final sip = added.firstWhere((e) => e.amount == 500000);
    expect(sip.kind, EntryKind.invest.id);
    expect(added.every((e) => !e.applied), isTrue);

    // Importing the same PDF again changes nothing.
    final again = await importer.plan(s, h);
    expect(again.missing, isEmpty);
    expect(again.extra, isEmpty);
    final r2 = await importer.apply(again);
    expect(r2.added, 0);
    expect((await bank(hdfc)).balance, 9255000 - 30000);
  });

  test('card PDF: spends, payments and refunds, dues set to total due', () async {
    final icici = await ledger.saveCard(
      name: 'ICICI Amazon',
      issuer: 'ICICI Bank',
      network: 'visa',
      last4: '9876',
      creditLimit: 20000000,
      spent: 0,
      expiry: '01/30',
    );
    final c = (type: Holder.card, id: icici);
    final s = StatementParser.parse(
      '''
ICICI Bank Credit Card Statement
Card Number 4315XXXXXXXX9876
Statement Date 18/11/2026 Payment Due Date 06/12/2026
Total Amount Due ₹12,345.67 Minimum Amount Due ₹620.00
21/10/2026 1234567890 AMAZON PAY INDIA BANGALORE IN 25 2,499.00
25/10/2026 1234567891 BBPS PAYMENT RECEIVED - THANK YOU 0 5,000.00 CR
10/11/2026 1234567893 AMAZON REFUND 0 299.00 Cr
'''
          .split('\n'),
    );
    expect(await importer.guessHolder(s), c);
    final plan = await importer.plan(s, c);
    expect(plan.missing.length, 3);
    await importer.apply(plan);
    final added = await entries();
    expect(added.firstWhere((e) => e.amount == 249900).kind, EntryKind.spend.id);
    expect(added.firstWhere((e) => e.amount == 500000).kind, EntryKind.cardBill.id);
    final refund = added.firstWhere((e) => e.amount == 29900);
    expect(refund.kind, EntryKind.income.id);
    expect(refund.category, Category.refund.id);
    final card = await (db.select(db.creditCards)..where((t) => t.id.equals(icici))).getSingle();
    expect(card.spent, 1234567);
  });

  test('monthly report numbers', () {
    Entry e(int id, String kind, int amount, String cat, DateTime at, {String? from}) => Entry(
      id: id,
      kind: kind,
      amount: amount,
      category: cat,
      at: at.millisecondsSinceEpoch,
      fromType: from,
      fromId: from == null ? null : 1,
      twinned: false,
      seenVia: '',
      source: 'manual',
      applied: true,
      needsReview: false,
    );
    final list = [
      e(1, 'spend', 10000, 'food', DateTime(2026, 11, 2), from: 'bank'),
      e(2, 'spend', 30000, 'shopping', DateTime(2026, 11, 2), from: 'card'),
      e(3, 'income', 500000, 'salary', DateTime(2026, 11, 1)),
      e(4, 'invest', 100000, 'investment', DateTime(2026, 11, 5), from: 'bank'),
      e(5, 'spend', 20000, 'food', DateTime(2026, 10, 9), from: 'bank'),
    ];
    final months = summarizeMonths(list, const YearMonth(2026, 11), 12);
    expect(months.length, 12);
    expect(months.first.month, const YearMonth(2025, 12));
    final nov = months.last;
    expect(nov.spent, 40000);
    expect(nov.invested, 100000);
    expect(nov.moneyIn, 500000);
    expect(nov.leftOver, 500000 - 40000 - 100000);
    expect(nov.fromBanks, 10000);
    expect(nov.fromCards, 30000);
    expect(nov.daily[1], 40000);
    expect(nov.daily.length, 30);
    expect(nov.sectors.first.key, Category.shopping);
    expect(nov.biggest.first.amount, 30000);
    expect(months[10].spent, 20000);
    expect(percentChange(months[10].spent, nov.spent), 100);
    expect(percentChange(0, 5), isNull);
  });
}
