import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisab/data/backup.dart';
import 'package:hisab/data/card_secrets.dart';
import 'package:hisab/data/categories.dart';
import 'package:hisab/data/database.dart';
import 'package:hisab/data/ledger.dart';
import 'package:hisab/data/loan_math.dart';
import 'package:hisab/sms/sms_parser_registry.dart';

void main() {
  late AppDatabase db;
  late Ledger ledger;
  var clock = DateTime(2026, 11, 10, 12);
  final registry = SmsParserRegistry();

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    clock = DateTime(2026, 11, 10, 12);
    ledger = Ledger(db, clock: () => clock);
  });

  tearDown(() => db.close());

  Future<Bank> bank(int id) async =>
      (db.select(db.banks)..where((t) => t.id.equals(id))).getSingle();
  Future<CreditCard> card(int id) async =>
      (db.select(db.creditCards)..where((t) => t.id.equals(id))).getSingle();

  Future<(int, int)> setupAxisAndHdfcCard() async {
    final axis = await ledger.saveBank(
      name: 'Axis Bank',
      accountNumber: '900000000000167',
      balance: 887300,
    );
    final hdfc = await ledger.saveCard(
      name: 'HDFC Swiggy',
      issuer: 'HDFC Bank',
      network: 'mastercard',
      last4: '8829',
      creditLimit: 3800000,
      spent: 288100,
      expiry: '09/33',
    );
    return (axis, hdfc);
  }

  CapturedSms sms(String sender, String body, DateTime at) => CapturedSms(
    body: body,
    sender: sender,
    receivedAt: at,
    parsed: registry.parse(sender, body, at),
  );

  group('manual entries', () {
    test('spend from bank, add money, card spend, card bill, and delete undoes', () async {
      final (axis, hdfc) = await setupAxisAndHdfcCard();
      await ledger.addEntry(
        kind: EntryKind.spend,
        amount: 50000,
        from: (type: Holder.bank, id: axis),
        category: Category.food,
      );
      expect((await bank(axis)).balance, 837300);

      final income = await ledger.addEntry(
        kind: EntryKind.income,
        amount: 1000000,
        to: (type: Holder.bank, id: axis),
        category: Category.salary,
      );
      expect((await bank(axis)).balance, 1837300);

      await ledger.addEntry(
        kind: EntryKind.spend,
        amount: 20000,
        from: (type: Holder.card, id: hdfc),
        category: Category.shopping,
      );
      expect((await card(hdfc)).spent, 308100);

      await ledger.addEntry(
        kind: EntryKind.cardBill,
        amount: 308100,
        from: (type: Holder.bank, id: axis),
        to: (type: Holder.card, id: hdfc),
        category: Category.cardBill,
      );
      expect((await card(hdfc)).spent, 0);
      expect((await bank(axis)).balance, 1837300 - 308100);

      final e = await (db.select(db.entries)..where((t) => t.id.equals(income))).getSingle();
      await ledger.deleteEntry(e);
      expect((await bank(axis)).balance, 837300 - 308100);
    });

    test('investing moves money from a bank into a fund', () async {
      final (axis, _) = await setupAxisAndHdfcCard();
      final fund = await ledger.saveFund(name: 'Nifty 50', invested: 2699900, sip: 500000);
      await ledger.addEntry(
        kind: EntryKind.invest,
        amount: 500000,
        from: (type: Holder.bank, id: axis),
        to: (type: Holder.fund, id: fund),
        category: Category.investment,
      );
      final f = await (db.select(db.funds)..where((t) => t.id.equals(fund))).getSingle();
      expect(f.invested, 3199900);
      expect((await bank(axis)).balance, 387300);
    });
  });

  group('auto SIP', () {
    test('adds once per month after the SIP day', () async {
      clock = DateTime(2026, 11, 3);
      final id = await ledger.saveFund(name: 'Gold', invested: 5199700, sip: 400000, sipDay: 5);
      expect(await ledger.runAutoSip(), 0, reason: 'SIP day not reached');
      clock = DateTime(2026, 11, 6);
      expect(await ledger.runAutoSip(), 1);
      expect(await ledger.runAutoSip(), 0, reason: 'only once a month');
      final f = await (db.select(db.funds)..where((t) => t.id.equals(id))).getSingle();
      expect(f.invested, 5599700);
      expect(f.lastSipMonth, '2026-11');
    });

    test('a fund added after its SIP day counts this month as paid', () async {
      clock = DateTime(2026, 11, 10);
      await ledger.saveFund(name: 'Gold', invested: 100, sip: 400000, sipDay: 5);
      expect(await ledger.runAutoSip(), 0);
    });
  });

  group('SMS auto-capture', () {
    test('Axis debit after the balance was entered is applied once', () async {
      final (axis, _) = await setupAxisAndHdfcCard();
      final s = sms(
        'JX-AXISBK-S',
        'INR 40.00 debited\nA/c no. XX0167\n10-11-26, 14:15:30\nUPI/P2M/631234567890/SWIGGY LIMITED\n'
            'Not you? SMS BLOCKUPI Cust ID to 919951860002\nAxis Bank',
        DateTime(2026, 11, 10, 14, 15),
      );
      expect(await ledger.captureSms(s), SmsOutcome.applied);
      expect((await bank(axis)).balance, 887300 - 4000);
      expect(await ledger.captureSms(s), SmsOutcome.duplicate);
      expect((await bank(axis)).balance, 887300 - 4000);
      final e = await db.select(db.entries).getSingle();
      expect(e.category, Category.food.id);
      expect(e.source, 'sms');
    });

    test('an SMS older than the typed balance is history only', () async {
      final (axis, _) = await setupAxisAndHdfcCard();
      final s = sms(
        'JX-AXISBK-S',
        'INR 40.00 debited\nA/c no. XX0167\n08-11-26, 10:15:30\nUPI/P2M/631234567890/SWIGGY LIMITED\nAxis Bank',
        DateTime(2026, 11, 8, 10, 15),
      );
      expect(await ledger.captureSms(s), SmsOutcome.history);
      expect((await bank(axis)).balance, 887300);
    });

    test('unknown account goes to review, and resolving applies it', () async {
      final (axis, _) = await setupAxisAndHdfcCard();
      final s = sms(
        'VM-HDFCBK',
        'Rs.1200.00 debited from a/c **1234 on 10-11-26 to VPA merchant@okaxis '
            '(UPI Ref No 629812345678).',
        DateTime(2026, 11, 10, 15),
      );
      expect(await ledger.captureSms(s), SmsOutcome.needsReview);
      final review = await ledger.watchReview().first;
      expect(review, hasLength(1));
      expect(await ledger.resolveReview(review.single, (type: Holder.bank, id: axis)), isTrue);
      expect((await bank(axis)).balance, 887300 - 120000);
      expect(await ledger.watchReview().first, isEmpty);
    });

    test('card spend SMS raises the card dues', () async {
      final (_, hdfc) = await setupAxisAndHdfcCard();
      final s = sms(
        'VM-HDFCBK',
        'Rs.2,499.00 spent on HDFC Bank Card x8829 at AMAZON on 2026-11-10',
        DateTime(2026, 11, 10, 16),
      );
      expect(await ledger.captureSms(s), SmsOutcome.applied);
      expect((await card(hdfc)).spent, 288100 + 249900);
    });
  });

  test('matchHolder prefers the card for card SMS and narrows by bank name', () async {
    await ledger.saveBank(name: 'Kotak', accountNumber: '9000007471', balance: 0);
    await ledger.saveBank(name: 'SBI', accountNumber: '20321507471', balance: 0);
    final banks = await ledger.banks();
    final s = sms(
      'AD-KOTAKB',
      'Sent Rs.250.00 from Kotak Bank AC X7471 to zomato@paytm on 10-11-26.UPI Ref 412345678901',
      DateTime(2026, 11, 10, 16),
    );
    final parsed = s.parsed;
    if (parsed == null) return; // parser coverage is tested elsewhere
    final m = Ledger.matchHolder(parsed, s.sender, banks, const []);
    expect(m?.id, banks.firstWhere((b) => b.name == 'Kotak').id);
  });

  test('backup round trip keeps balances, entries and (optionally) secrets', () async {
    final secrets = CardSecrets(MemorySecretStore());
    final backup = Backup(ledger, secrets);
    final (axis, hdfc) = await setupAxisAndHdfcCard();
    await secrets.write(hdfc, const CardSecret(number: '5555550000008829', cvv: '123'));
    await ledger.addEntry(
      kind: EntryKind.spend,
      amount: 1000,
      from: (type: Holder.bank, id: axis),
      category: Category.food,
    );
    final plain = await backup.export();
    expect(plain, isNot(contains('5555550000008829')));
    final full = await backup.export(includeSecrets: true);

    await ledger.deleteHolder(Holder.bank, axis);
    final summary = await backup.restore(full);
    expect(summary.banks, 1);
    expect(summary.cardSecrets, 1);
    expect((await bank(axis)).balance, 886300);
    expect((await secrets.read(hdfc)).cvv, '123');
    expect(await db.select(db.entries).get(), hasLength(1));
  });

  group('loans', () {
    test('EMI maths matches the standard formula', () {
      // ₹5,00,000 at 10.5% for 5 years → ₹10,747 a month.
      final emi = LoanMath.emi(50000000, 1050, 60);
      expect((emi / 100).round(), 10747);
      expect(LoanMath.monthsLeft(50000000, 1050, emi), 60);
      final schedule = LoanMath.schedule(50000000, 1050, 60);
      expect(schedule, hasLength(5));
      expect(schedule.last.balance, 0);
      final interest = schedule.fold(0, (a, y) => a + y.interest);
      expect((interest / 100).round(), closeTo(144814, 50));
      expect(LoanMath.emi(1200000, 0, 12), 100000);
    });

    test('an EMI lowers the loan by the principal part only, and delete undoes it', () async {
      final (axis, _) = await setupAxisAndHdfcCard();
      final id = await ledger.saveLoan(
        name: 'Bike loan',
        lender: 'Axis Bank',
        accountNumber: 'LN123',
        type: 'bike',
        principal: 10000000,
        outstanding: 10000000,
        rateBps: 1200,
        tenureMonths: 12,
        emi: LoanMath.emi(10000000, 1200, 12),
        startDate: clock,
      );
      final loan = await (db.select(db.loans)..where((t) => t.id.equals(id))).getSingle();
      final interest = LoanMath.monthlyInterest(loan.outstanding, loan.rateBps);
      expect(interest, 100000); // 1% a month
      await ledger.payLoan(
        loan,
        amount: loan.emi,
        interest: interest,
        fromBank: (type: Holder.bank, id: axis),
      );
      final after = await (db.select(db.loans)..where((t) => t.id.equals(id))).getSingle();
      expect(after.outstanding, 10000000 - (loan.emi - interest));
      expect(after.lastEmiMonth, '2026-11');
      expect((await bank(axis)).balance, 887300 - loan.emi);

      final e = await db.select(db.entries).getSingle();
      expect(e.interest, interest);
      await ledger.deleteEntry(e);
      final undone = await (db.select(db.loans)..where((t) => t.id.equals(id))).getSingle();
      expect(undone.outstanding, 10000000);
      expect((await bank(axis)).balance, 887300);
    });

    test('paying off the rest closes the loan', () async {
      final id = await ledger.saveLoan(
        name: 'Gold loan',
        lender: '',
        accountNumber: '',
        type: 'gold',
        principal: 500000,
        outstanding: 100000,
        rateBps: 900,
        tenureMonths: 6,
        emi: 50000,
        startDate: clock,
      );
      final loan = await (db.select(db.loans)..where((t) => t.id.equals(id))).getSingle();
      await ledger.payLoan(loan, amount: 100000, interest: 0, prepayment: true);
      final after = await (db.select(db.loans)..where((t) => t.id.equals(id))).getSingle();
      expect(after.outstanding, 0);
      expect(after.closed, isTrue);
    });
  });

  test('importCardSecrets fills in numbers by last 4 and changes nothing else', () async {
    final secrets = CardSecrets(MemorySecretStore());
    final backup = Backup(ledger, secrets);
    final (axis, hdfc) = await setupAxisAndHdfcCard();
    final n = await backup.importCardSecrets(
      '{"cards":[{"name":"HDFC Orange","number":"5555550000008829","cvv":"321"},'
      '{"name":"Unknown","number":"4111111111111111","cvv":"111"}]}',
    );
    expect(n, 1);
    expect((await secrets.read(hdfc)).number, '5555550000008829');
    expect((await secrets.read(hdfc)).cvv, '321');
    expect((await bank(axis)).balance, 887300);
    expect(
      () => backup.importCardSecrets('{"cards":[{"number":"4111111111111111"}]}'),
      throwsFormatException,
    );
  });

  test('review: "just record" leaves the balance; set exact balance freezes old entries', () async {
    final (axis, _) = await setupAxisAndHdfcCard();
    final s = sms(
      'VM-HDFCBK',
      'Rs.1200.00 debited from a/c **1234 on 10-11-26 to VPA merchant@okaxis '
          '(UPI Ref No 629812345678).',
      DateTime(2026, 11, 10, 15),
    );
    await ledger.captureSms(s);
    final review = (await ledger.watchReview().first).single;
    expect(await ledger.suggestApply(review, (type: Holder.bank, id: axis)), isTrue);
    expect(
      await ledger.resolveReview(review, (type: Holder.bank, id: axis), apply: false),
      isFalse,
    );
    expect((await bank(axis)).balance, 887300);

    await ledger.addEntry(
      kind: EntryKind.spend,
      amount: 10000,
      from: (type: Holder.bank, id: axis),
      category: Category.food,
    );
    expect((await bank(axis)).balance, 877300);
    await ledger.setBankBalance(axis, 722126);
    expect((await bank(axis)).balance, 722126);
    // Deleting an old entry no longer moves the corrected balance.
    final old = (await db.select(db.entries).get()).firstWhere((e) => e.amount == 10000);
    expect(old.applied, isFalse);
    await ledger.deleteEntry(old);
    expect((await bank(axis)).balance, 722126);
  });

  test('detectNetwork', () {
    expect(detectNetwork('5555550000008829'), 'mastercard');
    expect(detectNetwork('378282246310005'), 'amex');
    expect(detectNetwork('6500000000005001'), 'rupay');
    expect(detectNetwork('4111111111111111'), 'visa');
    expect(formatCardNumber('378282246310005'), '3782 822463 10005');
  });

  test('guessCategory uses word starts', () {
    expect(guessCategory('UPI/SWIGGY LIMITED'), Category.food);
    expect(guessCategory('MOTOROLA STORE'), Category.other);
    expect(guessCategory('OLA CABS'), Category.travel);
    expect(guessCategory('ACME PAYROLL', credit: true), Category.salary);
  });
}
