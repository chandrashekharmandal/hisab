import 'package:drift/drift.dart';

import 'categories.dart';
import 'database.dart';
import 'ledger.dart';
import 'split_math.dart';

/// Everything the Split screens show, loaded together and indexed once, so
/// screens never rescan every bill while building.
class SplitData {
  SplitData({
    required this.me,
    required this.people,
    required this.groups,
    required this.members,
    required this.bills,
    required this.shares,
  }) {
    for (final p in people) {
      _people[p.id] = p;
    }
    for (final g in groups) {
      _groups[g.id] = g;
    }
    for (final b in bills) {
      final s = shares[b.id] ?? const <SplitShare>[];
      final debts = billDebts(
        {for (final x in s) x.personId: x.paid},
        {for (final x in s) x.personId: x.owed},
      );
      _debts[b.id] = debts;
      for (final t in debts) {
        _pair[(t.from, t.to)] = (_pair[(t.from, t.to)] ?? 0) + t.amount;
      }
      final ids = {for (final x in s) x.personId};
      if (ids.contains(me.id)) {
        for (final id in ids) {
          (_byPerson[id] ??= []).add(b);
        }
      }
      final g = b.groupId;
      if (g != null) (_byGroup[g] ??= []).add(b);
    }
    friends = people.where((p) => !p.archived).toList();
  }

  final Person me;

  /// Everyone except you, including archived people.
  final List<Person> people;
  final List<SplitGroup> groups;

  /// groupId → member ids (always including you).
  final Map<int, List<int>> members;

  /// Newest first.
  final List<SplitBill> bills;
  final Map<int, List<SplitShare>> shares;

  final _people = <int, Person>{};
  final _groups = <int, SplitGroup>{};
  final _debts = <int, List<Transfer>>{};
  final _pair = <(int, int), int>{};
  final _byPerson = <int, List<SplitBill>>{};
  final _byGroup = <int, List<SplitBill>>{};
  final _nets = <int, Map<int, int>>{};
  final _settle = <int, List<Transfer>>{};

  /// People you haven't removed.
  late final List<Person> friends;

  Person? person(int id) => id == me.id ? me : _people[id];

  String name(int id) => id == me.id ? 'You' : (person(id)?.name ?? 'Someone');

  SplitGroup? group(int? id) => id == null ? null : _groups[id];

  List<Transfer> debtsOf(SplitBill b) => _debts[b.id] ?? const [];

  SplitShare? shareOf(SplitBill b, int personId) =>
      (shares[b.id] ?? const <SplitShare>[]).where((s) => s.personId == personId).firstOrNull;

  /// + means [personId] owes you; − means you owe them (all groups and
  /// non-group bills together).
  int balanceWith(int personId) =>
      (_pair[(personId, me.id)] ?? 0) - (_pair[(me.id, personId)] ?? 0);

  /// Same, limited to one bill.
  int billBalanceWith(SplitBill b, int personId) {
    var v = 0;
    for (final t in debtsOf(b)) {
      if (t.from == personId && t.to == me.id) v += t.amount;
      if (t.from == me.id && t.to == personId) v -= t.amount;
    }
    return v;
  }

  late final int owedToMe = friends
      .map((p) => balanceWith(p.id))
      .where((v) => v > 0)
      .fold(0, (a, v) => a + v);

  late final int iOwe = friends
      .map((p) => balanceWith(p.id))
      .where((v) => v < 0)
      .fold(0, (a, v) => a - v);

  List<SplitBill> groupBills(int groupId) => _byGroup[groupId] ?? const [];

  /// Bills you and [personId] are both part of, newest first.
  List<SplitBill> billsWith(int personId) => _byPerson[personId] ?? const [];

  /// Paid − owed for each member over the group's bills.
  Map<int, int> groupNets(int groupId) => _nets[groupId] ??= () {
    final nets = <int, int>{for (final id in members[groupId] ?? const <int>[]) id: 0};
    for (final b in groupBills(groupId)) {
      for (final s in shares[b.id] ?? const <SplitShare>[]) {
        nets[s.personId] = (nets[s.personId] ?? 0) + s.paid - s.owed;
      }
    }
    return nets;
  }();

  /// Payments that would settle the group: the fewest possible when
  /// simplify is on, otherwise one per pair that owes each other.
  List<Transfer> groupSettlements(int groupId) => _settle[groupId] ??= () {
    final g = group(groupId);
    if (g == null) return const <Transfer>[];
    if (g.simplify) return simplifyDebts(groupNets(groupId));
    final pair = <(int, int), int>{};
    for (final b in groupBills(groupId)) {
      for (final t in debtsOf(b)) {
        pair[(t.from, t.to)] = (pair[(t.from, t.to)] ?? 0) + t.amount;
      }
    }
    final out = <Transfer>[];
    final done = <(int, int)>{};
    for (final e in pair.entries) {
      final (a, b) = e.key;
      if (done.contains((b, a)) || done.contains((a, b))) continue;
      done.add((a, b));
      final net = e.value - (pair[(b, a)] ?? 0);
      if (net > 0) out.add(Transfer(a, b, net));
      if (net < 0) out.add(Transfer(b, a, -net));
    }
    return out;
  }();

  /// Total of the group's expenses (not payments).
  int groupSpent(int groupId) =>
      groupBills(groupId).where((b) => b.kind == 'expense').fold(0, (a, b) => a + b.amount);

  /// Your share of the group's expenses.
  int myGroupShare(int groupId) =>
      groupBills(groupId)
          .where((b) => b.kind == 'expense')
          .fold(0, (a, b) => a + (shareOf(b, me.id)?.owed ?? 0));

  /// Money lent/borrowed with [personId] that is still open, oldest first,
  /// with due dates.
  List<SplitBill> openLends(int personId) =>
      billsWith(personId).where((b) => b.kind == 'lend').toList().reversed.toList();
}

/// One person's part of a bill being saved.
class ShareRow {
  const ShareRow(this.personId, {this.paid = 0, this.owed = 0, this.input});

  final int personId;
  final int paid;
  final int owed;
  final int? input;
}

class SplitRepo {
  SplitRepo(this.ledger);

  final Ledger ledger;
  AppDatabase get db => ledger.db;

  /// Re-loads everything whenever any split table changes.
  Stream<SplitData> watch() => db
      .customSelect(
        'SELECT 1',
        readsFrom: {db.people, db.splitGroups, db.groupMembers, db.splitBills, db.splitShares},
      )
      .watch()
      .asyncMap((_) => load());

  Future<SplitData> load() async {
    final all = await db.select(db.people).get();
    var me = all.where((p) => p.isMe).firstOrNull;
    if (me == null) {
      final id = await db
          .into(db.people)
          .insert(PeopleCompanion.insert(name: 'You', isMe: const Value(true)));
      me = (await (db.select(db.people)..where((t) => t.id.equals(id))).getSingle());
    }
    final groups = await (db.select(
      db.splitGroups,
    )..orderBy([(g) => OrderingTerm.desc(g.createdAt)])).get();
    final members = <int, List<int>>{};
    for (final m in await db.select(db.groupMembers).get()) {
      members.putIfAbsent(m.groupId, () => []).add(m.personId);
    }
    final bills = await (db.select(
      db.splitBills,
    )..orderBy([(b) => OrderingTerm.desc(b.at), (b) => OrderingTerm.desc(b.id)])).get();
    final shares = <int, List<SplitShare>>{};
    for (final s in await db.select(db.splitShares).get()) {
      shares.putIfAbsent(s.billId, () => []).add(s);
    }
    final meId = me.id;
    return SplitData(
        me: me,
        people: all.where((p) => !p.isMe).toList()
          ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())),
        groups: groups,
        members: members,
        bills: bills,
        shares: shares,
      )
      ..members.forEach((_, ids) {
        if (!ids.contains(meId)) ids.insert(0, meId);
      });
  }

  // ---------------------------------------------------------------- people

  Future<int> savePerson({int? id, required String name, String phone = '', String? note}) async {
    final c = PeopleCompanion(
      name: Value(name.trim()),
      phone: Value(phone.trim()),
      note: Value(note == null || note.trim().isEmpty ? null : note.trim()),
      archived: const Value(false),
    );
    if (id == null) return db.into(db.people).insert(c);
    await (db.update(db.people)..where((t) => t.id.equals(id))).write(c);
    return id;
  }

  /// Removes a person with no bills; otherwise hides them (history stays).
  Future<void> deletePerson(int id) async {
    final used = await (db.select(db.splitShares)..where((s) => s.personId.equals(id))).get();
    if (used.isEmpty) {
      await (db.delete(db.groupMembers)..where((m) => m.personId.equals(id))).go();
      await (db.delete(db.people)..where((t) => t.id.equals(id))).go();
    } else {
      await (db.update(
        db.people,
      )..where((t) => t.id.equals(id))).write(const PeopleCompanion(archived: Value(true)));
    }
  }

  // ---------------------------------------------------------------- groups

  Future<int> saveGroup({
    int? id,
    required String name,
    required String kind,
    required bool simplify,
    required List<int> memberIds,
  }) => db.transaction(() async {
    final c = SplitGroupsCompanion(
      name: Value(name.trim()),
      kind: Value(kind),
      simplify: Value(simplify),
    );
    final gid =
        id ??
        await db
            .into(db.splitGroups)
            .insert(c.copyWith(createdAt: Value(ledger.now.millisecondsSinceEpoch)));
    if (id != null) {
      await (db.update(db.splitGroups)..where((t) => t.id.equals(id))).write(c);
    }
    await (db.delete(db.groupMembers)..where((m) => m.groupId.equals(gid))).go();
    final meId = (await load()).me.id;
    for (final p in {meId, ...memberIds}) {
      await db
          .into(db.groupMembers)
          .insert(GroupMembersCompanion.insert(groupId: gid, personId: p));
    }
    return gid;
  });

  /// Deletes the group and its bills (linked account entries are undone).
  Future<void> deleteGroup(int id) => db.transaction(() async {
    final bills = await (db.select(db.splitBills)..where((b) => b.groupId.equals(id))).get();
    for (final b in bills) {
      await deleteBill(b);
    }
    await (db.delete(db.groupMembers)..where((m) => m.groupId.equals(id))).go();
    await (db.delete(db.splitGroups)..where((t) => t.id.equals(id))).go();
  });

  // ---------------------------------------------------------------- bills

  /// Saves a bill and its shares. With [account], also records the money
  /// you paid or received in that bank/card (replacing any earlier link).
  Future<int> saveBill({
    SplitBill? existing,
    int? groupId,
    required String kind,
    required String title,
    required int amount,
    required Category category,
    required SplitMethod method,
    required DateTime at,
    String? note,
    DateTime? dueAt,
    required List<ShareRow> rows,
    HolderRef? account,
  }) => db.transaction(() async {
    final c = SplitBillsCompanion(
      groupId: Value(groupId),
      kind: Value(kind),
      title: Value(title.trim()),
      amount: Value(amount),
      category: Value(category.id),
      method: Value(method.id),
      at: Value(at.millisecondsSinceEpoch),
      note: Value(note == null || note.trim().isEmpty ? null : note.trim()),
      dueAt: Value(dueAt?.millisecondsSinceEpoch),
    );
    final int id;
    if (existing == null) {
      id = await db.into(db.splitBills).insert(c);
    } else {
      id = existing.id;
      await (db.update(db.splitBills)..where((t) => t.id.equals(id))).write(c);
      await (db.delete(db.splitShares)..where((s) => s.billId.equals(id))).go();
      await _unlinkEntry(existing.entryId);
    }
    for (final r in rows) {
      if (r.paid == 0 && r.owed == 0 && r.input == null) continue;
      await db
          .into(db.splitShares)
          .insert(
            SplitSharesCompanion.insert(
              billId: id,
              personId: r.personId,
              paid: Value(r.paid),
              owed: Value(r.owed),
              input: Value(r.input),
            ),
          );
    }
    int? entryId;
    if (account != null) {
      final meId = (await load()).me.id;
      final mine = rows.where((r) => r.personId == meId).firstOrNull;
      entryId = await _linkEntry(kind, title, category, at, mine, account, rows, meId);
    }
    await (db.update(
      db.splitBills,
    )..where((t) => t.id.equals(id))).write(SplitBillsCompanion(entryId: Value(entryId)));
    return id;
  });

  Future<void> deleteBill(SplitBill b) => db.transaction(() async {
    await _unlinkEntry(b.entryId);
    await (db.delete(db.splitShares)..where((s) => s.billId.equals(b.id))).go();
    await (db.delete(db.splitBills)..where((t) => t.id.equals(b.id))).go();
  });

  Future<void> _unlinkEntry(int? entryId) async {
    if (entryId == null) return;
    final e = await (db.select(db.entries)..where((t) => t.id.equals(entryId))).getSingleOrNull();
    if (e != null) await ledger.deleteEntry(e);
  }

  /// Money that actually left or reached your account because of this bill.
  Future<int?> _linkEntry(
    String kind,
    String title,
    Category category,
    DateTime at,
    ShareRow? mine,
    HolderRef account,
    List<ShareRow> rows,
    int meId,
  ) async {
    if (mine == null) return null;
    final others = rows.where((r) => r.personId != meId).toList();
    final otherName = others.length == 1 ? (await _name(others.first.personId)) : null;
    if (mine.paid > 0) {
      // You paid: an expense you covered, a friend you paid back, or money you lent.
      return switch (kind) {
        'expense' => ledger.addEntry(
          kind: EntryKind.spend,
          amount: mine.paid,
          from: account,
          category: category,
          merchant: title,
          note: 'Split · your share ${_rupees(mine.owed)}',
          at: at,
        ),
        'payment' => ledger.addEntry(
          kind: EntryKind.transfer,
          amount: mine.paid,
          from: account,
          category: Category.settle,
          merchant: otherName ?? title,
          note: 'Split settle-up',
          at: at,
        ),
        _ => ledger.addEntry(
          kind: EntryKind.transfer,
          amount: mine.paid,
          from: account,
          category: Category.lent,
          merchant: otherName ?? title,
          note: 'Money lent',
          at: at,
        ),
      };
    }
    if (mine.owed > 0 && kind != 'expense') {
      // Someone paid you back, or you borrowed: money came in.
      return ledger.addEntry(
        kind: EntryKind.income,
        amount: mine.owed,
        to: account,
        category: kind == 'payment' ? Category.settle : Category.borrowed,
        merchant: otherName ?? title,
        note: kind == 'payment' ? 'Split settle-up' : 'Money borrowed',
        at: at,
      );
    }
    return null;
  }

  Future<String?> _name(int id) async =>
      (await (db.select(db.people)..where((t) => t.id.equals(id))).getSingleOrNull())?.name;

  static String _rupees(int p) {
    final r = p ~/ 100;
    final f = p % 100;
    return f == 0 ? '₹$r' : '₹$r.${f.toString().padLeft(2, '0')}';
  }
}
