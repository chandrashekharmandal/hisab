import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisab/data/card_secrets.dart';
import 'package:hisab/data/categories.dart';
import 'package:hisab/data/database.dart';
import 'package:hisab/data/ledger.dart';
import 'package:hisab/data/providers.dart';
import 'package:hisab/data/split_math.dart';
import 'package:hisab/data/split_repo.dart';
import 'package:hisab/ui/split/split_pages.dart';
import 'package:hisab/ui/split/split_screen.dart';
import 'package:material_ui/material_ui.dart';

/// A heavy Split book: 30 friends, 8 groups, 1,200 bills.
Future<(int group, int friend)> seed(SplitRepo repo) async {
  final me = (await repo.load()).me.id;
  final friends = [for (var i = 0; i < 30; i++) await repo.savePerson(name: 'Friend $i')];
  final groups = [
    for (var g = 0; g < 8; g++)
      await repo.saveGroup(
        name: 'Group $g',
        kind: 'trip',
        simplify: g.isEven,
        memberIds: [for (var k = 0; k < 6; k++) friends[(g * 3 + k) % friends.length]],
      ),
  ];
  for (var i = 0; i < 1200; i++) {
    final g = groups[i % groups.length];
    final members = [
      me,
      for (var k = 0; k < 6; k++) friends[((i % groups.length) * 3 + k) % friends.length],
    ];
    final amount = 10000 + i * 37;
    final payer = members[i % members.length];
    final owed = computeOwed(SplitMethod.equal, amount, [
      for (final m in members) SplitInput(m),
    ]).owed!;
    await repo.saveBill(
      groupId: i % 5 == 0 ? null : g,
      kind: i % 17 == 0 ? 'payment' : (i % 23 == 0 ? 'lend' : 'expense'),
      title: 'Bill $i',
      amount: amount,
      category: Category.food,
      method: SplitMethod.equal,
      at: DateTime(2026, 1, 1).add(Duration(hours: i * 5)),
      dueAt: i % 23 == 0 ? DateTime(2027, 1, 1) : null,
      rows: [
        for (final m in members) ShareRow(m, paid: m == payer ? amount : 0, owed: owed[m] ?? 0),
      ],
    );
  }
  return (groups.first, friends.first);
}

void main() {
  testWidgets('Split stays fast with a big book and every page can go back', (tester) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = AppDatabase(NativeDatabase.memory());
    final ledger = Ledger(db);
    final repo = SplitRepo(ledger);
    late (int, int) ids;
    await tester.runAsync(() async => ids = await seed(repo));
    final (groupId, friendId) = ids;

    final sw = Stopwatch()..start();
    late SplitData d;
    await tester.runAsync(() async => d = await repo.load());
    // ignore: avoid_print
    print('load(): ${sw.elapsedMilliseconds} ms for ${d.bills.length} bills');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          secretStoreProvider.overrideWithValue(MemorySecretStore()),
        ],
        child: const MaterialApp(home: SplitScreen()),
      ),
    );
    Future<void> settle() async {
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    // Debug-mode timings include compiling code the first time it runs:
    // keep the best of three.
    Future<int> timed(Future<void> Function() action, {Future<void> Function()? undo}) async {
      var best = 1 << 30;
      for (var i = 0; i < 3; i++) {
        final s = Stopwatch()..start();
        await action();
        final ms = s.elapsedMilliseconds;
        if (ms < best) best = ms;
        if (undo != null && i < 2) await undo();
      }
      return best;
    }

    await settle();
    expect(find.text('Friends · 30'), findsOneWidget);

    final report = <String, int>{};
    report['rebuild Split home'] = await timed(() async {
      tester.element(find.byType(SplitScreen)).markNeedsBuild();
      await tester.pump();
    });
    Future<void> tab(String label) async {
      await tester.tap(find.textContaining(label));
      await tester.pump();
    }

    report['Groups tab'] = await timed(() => tab('Groups'), undo: () => tab('Friends'));
    report['Activity tab'] = await timed(() => tab('Activity'), undo: () => tab('Friends'));

    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    Future<void> open(Widget page) async {
      unawaitedPush(nav, page);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    Future<void> back() async {
      nav.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    report['open group'] = await timed(() => open(GroupScreen(groupId: groupId)), undo: back);
    expect(find.text('Group 0'), findsWidgets);
    report['back from group'] = await timed(back, undo: () => open(GroupScreen(groupId: groupId)));
    report['open friend'] = await timed(() => open(FriendScreen(personId: friendId)), undo: back);
    expect(find.text('Friend 0'), findsWidgets);
    report['back from friend'] = await timed(
      back,
      undo: () => open(FriendScreen(personId: friendId)),
    );

    // A page whose group was deleted must still have a way back.
    unawaitedPush(nav, const GroupScreen(groupId: 99999));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(BackButton), findsOneWidget);
    nav.pop();
    await tester.pump(const Duration(milliseconds: 400));

    // ignore: avoid_print
    print(report.entries.map((e) => '${e.key}: ${e.value} ms').join('\n'));
    expect(tester.takeException(), isNull);
    for (final e in report.entries) {
      expect(e.value, lessThan(150), reason: '${e.key} took ${e.value} ms');
    }

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(db.close);
  });
}

void unawaitedPush(NavigatorState nav, Widget page) {
  nav.push(MaterialPageRoute<void>(builder: (_) => page));
}
