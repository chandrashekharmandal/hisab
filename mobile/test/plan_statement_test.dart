import 'dart:convert';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisab/core/util/dates.dart';
import 'package:hisab/data/backup.dart';
import 'package:hisab/data/card_secrets.dart';
import 'package:hisab/data/categories.dart';
import 'package:hisab/data/database.dart';
import 'package:hisab/data/ledger.dart';
import 'package:hisab/data/plan.dart';
import 'package:hisab/sms/sms_channel.dart';
import 'package:hisab/sms/sms_parser_registry.dart';
import 'package:hisab/sms/sms_sync.dart';
import 'package:hisab/sms/sms_text.dart';
import 'package:hisab/sms/statement_sms.dart';

// Account and card numbers here are made up.
void main() {
  final registry = SmsParserRegistry();
  final received = DateTime(2026, 11, 19, 9);

  group('card statement SMS', () {
    test('HDFC style: total, minimum, due date and card digits', () {
      final s = StatementSmsParser.parse(
        'Your HDFC Bank Credit Card XX4321 statement has been generated. '
        'Total Amt Due: Rs.12,345.67, Min Amt Due: Rs.620.00. Payment due date 05-Dec-26.',
        received,
      )!;
      expect(s.lastFour, '4321');
      expect(s.totalDue.paise, 1234567);
      expect(s.minDue?.paise, 62000);
      expect(s.dueDate, '2026-12-05');
      expect(s.statementDate, '2026-11-19');
    });

    test('ICICI style with a statement date', () {
      final s = StatementSmsParser.parse(
        'Statement for ICICI Bank Credit Card XX9876 dated 18-Nov-26: Total Amount Due '
        'INR 5,000.00; Minimum Amount Due INR 250.00; Due by 06-Dec-26.',
        received,
      )!;
      expect(s.lastFour, '9876');
      expect(s.totalDue.paise, 500000);
      expect(s.statementDate, '2026-11-18');
      expect(s.dueDate, '2026-12-06');
    });

    test('a zero statement is still a statement', () {
      final s = StatementSmsParser.parse(
        'Axis Bank Credit Card XX1111 statement generated. Total Due: INR 0.00. Min Due: INR 0.00',
        received,
      )!;
      expect(s.totalDue.paise, 0);
    });

    test('reminders without a statement and payments are not statements', () {
      expect(
        StatementSmsParser.parse(
          'Payment of Rs 5,000 for your card XX1111 is due on 05-Dec. Total amount due Rs 5,000',
          received,
        ),
        isNull,
      );
      expect(
        StatementSmsParser.parse(
          'Rs.2,499.00 spent on HDFC Bank Card x4321 at AMAZON on 2026-11-08',
          received,
        ),
        isNull,
      );
    });
  });

  group('filtering bank and card messages', () {
    test('statements and reminders are never payments, even with "paid" in them', () {
      const bodies = [
        'Your HDFC Bank Credit Card XX4321 statement is generated. Total Due Rs.12,345. '
            'If already paid, please ignore.',
        'Reminder: Rs 5,000 on your SBI Card ending 1111. Ignore if already paid.',
        'Your ICICI Bank Credit Card XX9876 credit limit has been increased to Rs 2,00,000.',
        'E-mandate registered for Rs 999 on your HDFC Bank Card XX4321 for NETFLIX.',
        'Your Axis Bank Credit Card XX1111 has been activated. Spend Rs 5000 for rewards.',
      ];
      for (final b in bodies) {
        expect(registry.parse('VM-HDFCBK-S', b, received), isNull, reason: b);
      }
      expect(SmsText.ignoreReason(bodies.first), 'statement');
      expect(SmsText.ignoreReason(bodies[2]), 'notice');
    });

    test('real card and bank payments still parse', () {
      final card = registry.parse(
        'VM-HDFCBK-S',
        'Rs.2,499.00 spent on HDFC Bank Card x4321 at AMAZON on 2026-11-08',
        received,
      );
      expect(card?.amount.paise, 249900);
      final bank = registry.parse(
        'JX-AXISBK-S',
        'INR 500.00 debited A/c no. XX1234 08-11-26 10:00:00 UPI/P2M/629812345678/SWIGGY',
        received,
      );
      expect(bank?.amount.paise, 50000);
    });
  });

  group('ledger', () {
    late AppDatabase db;
    late Ledger ledger;
    var clock = DateTime(2026, 12, 7, 12);

    setUp(() {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase(NativeDatabase.memory());
      clock = DateTime(2026, 12, 7, 12);
      ledger = Ledger(db, clock: () => clock);
    });
    tearDown(() => db.close());

    Future<Bank> bank(int id) => (db.select(db.banks)..where((t) => t.id.equals(id))).getSingle();
    Future<CreditCard> card(int id) =>
        (db.select(db.creditCards)..where((t) => t.id.equals(id))).getSingle();
    Future<Entry> entry(int id) =>
        (db.select(db.entries)..where((t) => t.id.equals(id))).getSingle();

    final nov30 = DateTime(2026, 11, 30, 23, 59, 59, 999);

    test('bank statement: closing balance plus what came after it', () async {
      final axis = await ledger.saveBank(
        name: 'Axis Bank',
        accountNumber: '9000001234',
        balance: 0,
      );
      final b = (type: Holder.bank, id: axis);
      final before = await ledger.addEntry(
        kind: EntryKind.spend,
        amount: 30000,
        from: b,
        category: Category.food,
        at: DateTime(2026, 11, 20),
      );
      final after = await ledger.addEntry(
        kind: EntryKind.spend,
        amount: 50000,
        from: b,
        category: Category.food,
        at: DateTime(2026, 12, 2),
      );
      final salary = await ledger.addEntry(
        kind: EntryKind.income,
        amount: 1000000,
        to: b,
        category: Category.salary,
        at: DateTime(2026, 12, 1),
      );
      // Older SMS-history that never touched the balance but is after the statement.
      final history = await ledger.addEntry(
        kind: EntryKind.spend,
        amount: 20000,
        from: b,
        category: Category.shopping,
        at: DateTime(2026, 12, 3),
        applied: false,
      );

      final check = await ledger.checkStatement(b, closing: 2500000, asOf: nov30);
      expect(check.added, 1000000);
      expect(check.removed, 70000);
      expect(check.newBalance, 2500000 + 1000000 - 70000);
      expect(check.entries, 3);

      await ledger.applyStatement(b, closing: 2500000, asOf: nov30);
      expect((await bank(axis)).balance, 3430000);
      expect((await bank(axis)).balanceAsOf, nov30.millisecondsSinceEpoch);
      expect((await entry(before)).applied, isFalse);
      expect((await entry(after)).applied, isTrue);
      expect((await entry(salary)).applied, isTrue);
      expect((await entry(history)).applied, isTrue);

      // Deleting a pre-statement entry can't move the balance any more.
      await ledger.deleteEntry(await entry(before));
      expect((await bank(axis)).balance, 3430000);
      // Deleting one after it does.
      await ledger.deleteEntry(await entry(history));
      expect((await bank(axis)).balance, 3450000);
      expect((await ledger.lastStatement(b))?.closing, 2500000);

      // A late SMS from before the statement is history only.
      final late = CapturedSms(
        sender: 'JX-AXISBK-S',
        body: 'INR 700.00 debited A/c no. XX1234 25-11-26 10:00:00 UPI/P2M/629812345678/ZOMATO',
        receivedAt: DateTime(2026, 11, 25, 10),
        parsed: registry.parse(
          'JX-AXISBK-S',
          'INR 700.00 debited A/c no. XX1234 25-11-26 10:00:00 UPI/P2M/629812345678/ZOMATO',
          DateTime(2026, 11, 25, 10),
        ),
      );
      expect(await ledger.captureSms(late), SmsOutcome.history);
      expect((await bank(axis)).balance, 3450000);
    });

    test('card statement: total due plus spends minus payments after it', () async {
      final axis = await ledger.saveBank(
        name: 'Axis Bank',
        accountNumber: '9000001234',
        balance: 5000000,
      );
      final hdfc = await ledger.saveCard(
        name: 'HDFC Millennia',
        issuer: 'HDFC Bank',
        network: 'visa',
        last4: '4321',
        creditLimit: 10000000,
        spent: 999,
        expiry: '01/30',
      );
      final c = (type: Holder.card, id: hdfc);
      await ledger.addEntry(
        kind: EntryKind.spend,
        amount: 40000,
        from: c,
        category: Category.shopping,
        at: DateTime(2026, 11, 22),
      );
      await ledger.addEntry(
        kind: EntryKind.cardBill,
        amount: 100000,
        from: (type: Holder.bank, id: axis),
        to: c,
        category: Category.cardBill,
        at: DateTime(2026, 11, 25),
      );
      final stmt = DateTime(2026, 11, 18, 23, 59, 59, 999);
      final check = await ledger.applyStatement(c, closing: 1234567, asOf: stmt);
      expect(check.added, 40000);
      expect(check.removed, 100000);
      expect((await card(hdfc)).spent, 1234567 + 40000 - 100000);
      // The bank side of the bill payment is untouched.
      expect((await bank(axis)).balance, 5000000 - 100000);
    });

    test('statement SMS is remembered for the right card, newest wins', () async {
      final hdfc = await ledger.saveCard(
        name: 'HDFC Millennia',
        issuer: 'HDFC Bank',
        network: 'visa',
        last4: '4321',
        creditLimit: 10000000,
        spent: 0,
        expiry: '01/30',
      );
      final sync = SmsSync(SmsChannel(), registry, ledger);
      final pasted = parsePasted(
        'Statement for HDFC Bank Credit Card XX4321 dated 18-Nov-26: Total Amount Due '
        'Rs 12,345.00; Minimum Amount Due Rs 620.00; Due by 05-Dec-26.',
        registry,
      );
      final summary = await sync.importPasted(pasted);
      expect(summary.statements, 1);
      expect(summary.recorded, 0);
      final s = (await ledger.cardStatement(hdfc))!;
      expect(s.due, 1234500);
      expect(s.min, 62000);
      expect(s.date, DateTime(2026, 11, 18));
      expect(s.dueDate, DateTime(2026, 12, 5));

      final older = StatementSmsParser.parse(
        'HDFC Bank Credit Card XX4321 statement dated 18-Oct-26. Total Amount Due Rs 9.00',
        DateTime(2026, 10, 19),
      )!;
      expect(await ledger.recordCardStatement(older, 'VM-HDFCBK-S'), isTrue);
      expect((await ledger.cardStatement(hdfc))!.due, 1234500);
      expect(await db.select(db.entries).get(), isEmpty);
    });

    test('sectors: tagging one payment teaches the merchant', () async {
      final axis = await ledger.saveBank(
        name: 'Axis Bank',
        accountNumber: '9000001234',
        balance: 5000000,
      );
      final b = (type: Holder.bank, id: axis);
      final a = await ledger.addEntry(
        kind: EntryKind.spend,
        amount: 10000,
        from: b,
        merchant: 'GYMKHANA',
        category: Category.other,
        at: DateTime(2026, 12, 1),
      );
      final a2 = await ledger.addEntry(
        kind: EntryKind.spend,
        amount: 10000,
        from: b,
        merchant: 'Gymkhana',
        category: Category.other,
        at: DateTime(2026, 11, 1),
      );
      expect(await ledger.sameMerchantCount(await entry(a)), 1);
      final n = await ledger.categorize(await entry(a), Category.health);
      expect(n, 1);
      expect((await entry(a2)).category, Category.health.id);

      // A new SMS to the same merchant lands in the learned sector.
      const body =
          'INR 900.00 debited A/c no. XX1234 05-12-26 10:00:00 UPI/P2M/629812349999/GYMKHANA';
      final at = DateTime(2026, 12, 5, 10);
      await ledger.captureSms(
        CapturedSms(
          sender: 'JX-AXISBK-S',
          body: body,
          receivedAt: at,
          parsed: registry.parse('JX-AXISBK-S', body, at),
        ),
      );
      final newest = (await ledger.watchEntries(limit: 1).first).single;
      expect(newest.amount, 90000);
      expect(newest.category, Category.health.id);

      // Without learning only that one entry changes.
      final n2 = await ledger.categorize(await entry(a), Category.education, learn: false);
      expect(n2, 0);
      expect((await entry(a2)).category, Category.health.id);
    });

    test('plans: save, find the latest earlier one, and survive a backup', () async {
      final store = PlanStore(ledger);
      const nov = YearMonth(2026, 11);
      const dec = YearMonth(2026, 12);
      expect(await store.load(dec), isNull);
      const plan = MonthPlan(
        income: 8000000,
        limits: {Category.food: 600000, Category.rent: 2000000},
      );
      await store.save(nov, plan);
      expect(await store.load(nov), plan);
      final latest = await store.latestBefore(dec);
      expect(latest?.$1, nov);
      expect(latest?.$2, plan);
      expect(await store.latestBefore(nov), isNull);

      await ledger.saveBank(name: 'Axis Bank', accountNumber: '9000001234', balance: 100);
      await ledger.setPref('categoryRules', jsonEncode({'gymkhana fitness': 'health'}));
      final backup = Backup(ledger, CardSecrets(MemorySecretStore()));
      final json = await backup.export();
      await store.clear(nov);
      await ledger.deletePref('categoryRules');
      await backup.restore(json);
      expect(await store.load(nov), plan);
      expect((await ledger.categoryRules())['gymkhana fitness'], 'health');

      // An empty plan removes the month's plan.
      await store.save(nov, const MonthPlan());
      expect(await store.load(nov), isNull);
    });
  });

  group('spend breakdown', () {
    Entry e(int id, String kind, int amount, String category, {bool review = false}) => Entry(
      id: id,
      kind: kind,
      amount: amount,
      category: category,
      at: 0,
      twinned: false,
      seenVia: '',
      source: 'manual',
      applied: true,
      needsReview: review,
    );

    test('counts spends, EMIs and investments by sector; not bills or transfers', () {
      final b = SpendBreakdown.of([
        e(1, 'spend', 30000, 'food'),
        e(2, 'spend', 20000, 'food'),
        e(3, 'loanEmi', 1500000, 'emi'),
        e(4, 'invest', 500000, 'investment'),
        e(5, 'cardBill', 900000, 'cardBill'),
        e(6, 'transfer', 100000, 'transfer'),
        e(7, 'income', 8000000, 'salary'),
        e(8, 'spend', 12345, 'other'),
        e(9, 'spend', 99999, 'food', review: true),
      ]);
      expect(b.of(Category.food), 50000);
      expect(b.of(Category.emi), 1500000);
      expect(b.of(Category.investment), 500000);
      expect(b.of(Category.cardBill), 0);
      expect(b.total, 50000 + 1500000 + 500000 + 12345);
      expect(b.income, 8000000);
      expect(b.unsorted.single.id, 8);
      expect(b.ranked.first.key, Category.emi);

      final p = b.toPlan();
      expect(p.limits[Category.food], 50000);
      expect(p.limits[Category.other], 50000);
      expect(p.limits[Category.emi], 1500000);
      expect(p.income, 8000000);
    });

    test('plan JSON ignores junk', () {
      expect(MonthPlan.fromJson('nope'), isNull);
      final p = MonthPlan.fromJson('{"income":-5,"limits":{"food":100,"salary":5,"x":"y"}}')!;
      expect(p.income, 0);
      expect(p.limits, {Category.food: 100});
      expect(p.unplanned, -100);
    });
  });
}
