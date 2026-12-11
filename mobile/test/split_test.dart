import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisab/data/backup.dart';
import 'package:hisab/data/card_secrets.dart';
import 'package:hisab/data/categories.dart';
import 'package:hisab/data/database.dart';
import 'package:hisab/data/ledger.dart';
import 'package:hisab/data/split_math.dart';
import 'package:hisab/data/split_repo.dart';

void main() {
  group('split maths', () {
    test('apportion always adds up', () {
      expect(apportion(100000, [1, 1, 1]), [33334, 33333, 33333]);
      expect(apportion(1000, [1, 2, 7]).fold(0, (a, b) => a + b), 1000);
    });

    test('every method', () {
      const people = [SplitInput(1), SplitInput(2), SplitInput(3)];
      expect(computeOwed(SplitMethod.equal, 90000, people).owed, {1: 30000, 2: 30000, 3: 30000});
      expect(
        computeOwed(SplitMethod.equal, 90000, const [
          SplitInput(1),
          SplitInput(2, included: false),
          SplitInput(3),
        ]).owed,
        {1: 45000, 3: 45000},
      );
      expect(
        computeOwed(SplitMethod.exact, 90000, const [
          SplitInput(1, value: 10000),
          SplitInput(2, value: 30000),
          SplitInput(3, value: 50000),
        ]).owed,
        {1: 10000, 2: 30000, 3: 50000},
      );
      expect(
        computeOwed(SplitMethod.exact, 90000, const [SplitInput(1, value: 10000)]).error,
        contains('still to assign'),
      );
      expect(
        computeOwed(SplitMethod.percent, 100000, const [
          SplitInput(1, value: 5000),
          SplitInput(2, value: 2500),
          SplitInput(3, value: 2500),
        ]).owed,
        {1: 50000, 2: 25000, 3: 25000},
      );
      expect(
        computeOwed(SplitMethod.percent, 100000, const [SplitInput(1, value: 5000)]).error,
        isNotNull,
      );
      expect(
        computeOwed(SplitMethod.shares, 120000, const [
          SplitInput(1, value: 2),
          SplitInput(2, value: 1),
          SplitInput(3, value: 1),
        ]).owed,
        {1: 60000, 2: 30000, 3: 30000},
      );
      // ₹900 with person 1 paying ₹150 extra: (900 − 150) / 3 = 250 each, +150.
      expect(
        computeOwed(SplitMethod.adjust, 90000, const [
          SplitInput(1, value: 15000),
          SplitInput(2),
          SplitInput(3),
        ]).owed,
        {1: 40000, 2: 25000, 3: 25000},
      );
    });

    test('multi-payer debts and simplification', () {
      // A paid 600, B paid 300; split 3 ways (300 each). C owes 300 in total.
      final debts = billDebts({1: 60000, 2: 30000}, {1: 30000, 2: 30000, 3: 30000});
      expect(debts.single.from, 3);
      expect(debts.single.to, 1);
      expect(debts.single.amount, 30000);
      // A→B 100, B→C 100 simplifies to A→C 100.
      final s = simplifyDebts({1: -10000, 2: 0, 3: 10000});
      expect(s, hasLength(1));
      expect((s.single.from, s.single.to, s.single.amount), (1, 3, 10000));
    });
  });

  group('split repo', () {
    late AppDatabase db;
    late Ledger ledger;
    late SplitRepo repo;

    setUp(() {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase(NativeDatabase.memory());
      ledger = Ledger(db, clock: () => DateTime(2026, 11, 10, 12));
      repo = SplitRepo(ledger);
    });
    tearDown(() => db.close());

    test('group expense, balances, settle up, lend and account link', () async {
      final bank = await ledger.saveBank(name: 'Axis Bank', accountNumber: '1', balance: 1000000);
      final a = await repo.savePerson(name: 'Rahul');
      final b = await repo.savePerson(name: 'Priya');
      final g = await repo.saveGroup(name: 'Goa', kind: 'trip', simplify: true, memberIds: [a, b]);
      var d = await repo.load();
      final me = d.me.id;
      expect(d.members[g], containsAll([me, a, b]));

      // I paid ₹900 for dinner, split equally, and it came out of Axis.
      await repo.saveBill(
        groupId: g,
        kind: 'expense',
        title: 'Dinner',
        amount: 90000,
        category: Category.food,
        method: SplitMethod.equal,
        at: DateTime(2026, 11, 9),
        rows: [
          ShareRow(me, paid: 90000, owed: 30000),
          ShareRow(a, owed: 30000),
          ShareRow(b, owed: 30000),
        ],
        account: (type: Holder.bank, id: bank),
      );
      d = await repo.load();
      expect(d.balanceWith(a), 30000);
      expect(d.balanceWith(b), 30000);
      expect(d.owedToMe, 60000);
      expect(d.groupNets(g)[me], 60000);
      expect(d.groupSettlements(g), hasLength(2));
      expect(d.myGroupShare(g), 30000);
      final bankRow = await (db.select(db.banks)..where((t) => t.id.equals(bank))).getSingle();
      expect(bankRow.balance, 1000000 - 90000);

      // Rahul pays me back.
      await repo.saveBill(
        groupId: g,
        kind: 'payment',
        title: 'Rahul paid You',
        amount: 30000,
        category: Category.settle,
        method: SplitMethod.exact,
        at: DateTime(2026, 11, 10),
        rows: [ShareRow(a, paid: 30000), ShareRow(me, owed: 30000)],
      );
      d = await repo.load();
      expect(d.balanceWith(a), 0);

      // I borrowed ₹2,000 from Priya, due next month.
      await repo.saveBill(
        kind: 'lend',
        title: 'Borrowed from Priya',
        amount: 200000,
        category: Category.borrowed,
        method: SplitMethod.exact,
        at: DateTime(2026, 11, 10),
        dueAt: DateTime(2026, 12, 10),
        rows: [ShareRow(b, paid: 200000), ShareRow(me, owed: 200000)],
      );
      d = await repo.load();
      expect(d.balanceWith(b), 30000 - 200000);
      expect(d.iOwe, 170000);
      expect(d.openLends(b), hasLength(1));

      // Deleting the dinner undoes its bank entry too.
      final dinner = d.bills.firstWhere((x) => x.title == 'Dinner');
      await repo.deleteBill(dinner);
      final after = await (db.select(db.banks)..where((t) => t.id.equals(bank))).getSingle();
      expect(after.balance, 1000000);
    });

    test('backup keeps split data', () async {
      await ledger.saveBank(name: 'Axis Bank', accountNumber: '1', balance: 100);
      final a = await repo.savePerson(name: 'Rahul');
      final me = (await repo.load()).me.id;
      await repo.saveBill(
        kind: 'lend',
        title: 'Lent',
        amount: 50000,
        category: Category.lent,
        method: SplitMethod.exact,
        at: DateTime(2026, 11, 10),
        rows: [ShareRow(me, paid: 50000), ShareRow(a, owed: 50000)],
      );
      final backup = Backup(ledger, CardSecrets(MemorySecretStore()));
      final json = await backup.export();
      await backup.restore(json);
      final d = await repo.load();
      expect(d.balanceWith(a), 50000);
      expect((await db.select(db.people).get()).where((p) => p.isMe), hasLength(1));
    });
  });
}
