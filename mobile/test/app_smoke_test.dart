import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisab/app.dart';
import 'package:hisab/data/backup.dart';
import 'package:hisab/data/card_secrets.dart';
import 'package:hisab/data/database.dart';
import 'package:hisab/data/ledger.dart';
import 'package:hisab/data/providers.dart';
import 'package:material_ui/material_ui.dart';

const fixture = '''
{
  "format": "hisab-backup",
  "banks": [
    {"id": 1, "name": "State Bank of India (SBI)", "accountNumber": "11112222333", "balance": "7221.26"},
    {"id": 2, "name": "Axis Bank", "accountNumber": "999988887777016", "balance": "8873"}
  ],
  "cards": [
    {"id": 1, "name": "Test Coral", "issuer": "ICICI Bank", "number": "6528000000001234",
     "limit": "300000", "spent": "91833", "expiry": "10/33", "cvv": "999"}
  ],
  "funds": [{"id": 1, "name": "Gold Fund", "invested": "51997", "sip": "4000"}],
  "stocks": [{"id": 1, "name": "Tata Steel", "invested": "420"}]
}
''';

void main() {
  testWidgets('home shows the three totals and every tab opens', (tester) async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final db = AppDatabase(NativeDatabase.memory());
    final secrets = MemorySecretStore();
    final ledger = Ledger(db);
    await tester.runAsync(() async {
      await Backup(ledger, CardSecrets(secrets)).restore(fixture);
      await ledger.setPref('seeded', 'test');
      await ledger.setPref('startOver.2026-11-10', 'test');
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          secretStoreProvider.overrideWithValue(secrets),
        ],
        child: const HisabApp(),
      ),
    );
    Future<void> settle() async {
      for (var i = 0; i < 12; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await settle();

    // 3 · Total = investments (51,997 + 420) + cash (7,221.26 + 8,873).
    expect(find.text('₹68,511.26', findRichText: true), findsOneWidget);
    // 1 · Stocks & MF, 2 · Cash in banks.
    expect(find.text('Stocks & MF'), findsOneWidget);
    expect(find.text('₹52,417'), findsWidgets);
    expect(find.text('Cash in banks'), findsWidgets);
    expect(find.text('₹16,094'), findsWidgets);

    // Swipe left from Home → Activity.
    await tester.fling(find.byType(PageView), const Offset(-500, 0), 1500);
    await settle();
    expect(find.text('Timeline'), findsOneWidget);
    expect(find.text('Apps'), findsOneWidget);
    expect(find.text('Plan'), findsOneWidget);
    expect(find.text('Bank accounts'), findsOneWidget);
    expect(find.text('Credit cards'), findsOneWidget);

    await tester.tap(find.text('Wealth'));
    await settle();
    // Wealth shows the full total and the bank balances too.
    expect(find.text('Banks · 2'), findsOneWidget);
    expect(find.text('Axis Bank'), findsWidgets);
    expect(find.text('₹8,873'), findsWidgets);
    await tester.tap(find.text('Funds · 1'));
    await settle();
    expect(find.text('Gold Fund'), findsOneWidget);

    await tester.tap(find.text('Split'));
    await settle();
    expect(find.text('No friends yet'), findsOneWidget);

    await tester.tap(find.text('Loans'));
    await settle();
    expect(find.text('No active loans'), findsOneWidget);
    expect(find.text('EMI calculator'), findsOneWidget);

    await tester.tap(find.text('Vault'));
    await settle();
    expect(find.text('Show all details'), findsOneWidget);
    expect(find.text('Axis Bank'), findsWidgets);
    expect(find.text('•••• 7016'), findsOneWidget);
    // Card number is masked until unlocked.
    expect(find.textContaining('6528'), findsNothing);

    await tester.tap(find.text('Activity'));
    await settle();
    expect(find.text('No entries'), findsOneWidget);
    await tester.tap(find.text('Credit cards'));
    await settle();
    expect(find.text('No entries'), findsOneWidget);

    // Plan: nothing yet, then the editor opens.
    await tester.tap(find.text('Plan'));
    await settle();
    expect(find.text('Make my plan'), findsOneWidget);
    await tester.tap(find.text('Make my plan'));
    await settle();
    expect(find.text('Save plan'), findsOneWidget);
    expect(find.text('Food & dining'), findsOneWidget);
    await tester.pageBack();
    await settle();

    // Unmount so drift stream subscriptions are cancelled, then let their
    // clean-up timers run in fake time.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
