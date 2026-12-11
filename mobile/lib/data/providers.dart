import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/util/dates.dart';
import '../sms/sms_channel.dart';
import '../sms/sms_parser_registry.dart';
import '../sms/sms_sync.dart';
import 'backup.dart';
import 'card_secrets.dart';
import 'database.dart';
import 'ledger.dart';
import 'plan.dart';
import 'split_repo.dart';

/// Overridden in `main()` (and in tests with an in-memory database).
final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final secretStoreProvider = Provider<SecretStore>((ref) => const KeystoreSecretStore());

final ledgerProvider = Provider<Ledger>((ref) => Ledger(ref.watch(databaseProvider)));

final cardSecretsProvider = Provider<CardSecrets>(
  (ref) => CardSecrets(ref.watch(secretStoreProvider)),
);

final backupProvider = Provider<Backup>(
  (ref) => Backup(ref.watch(ledgerProvider), ref.watch(cardSecretsProvider)),
);

final smsChannelProvider = Provider<SmsChannel>((ref) => SmsChannel());

final smsRegistryProvider = Provider<SmsParserRegistry>((ref) => SmsParserRegistry());

final smsSyncProvider = Provider<SmsSync>(
  (ref) => SmsSync(
    ref.watch(smsChannelProvider),
    ref.watch(smsRegistryProvider),
    ref.watch(ledgerProvider),
  ),
);

final splitRepoProvider = Provider<SplitRepo>((ref) => SplitRepo(ref.watch(ledgerProvider)));

final splitProvider = StreamProvider<SplitData>((ref) => ref.watch(splitRepoProvider).watch());

final banksProvider = StreamProvider<List<Bank>>((ref) => ref.watch(ledgerProvider).watchBanks());

final cardsProvider = StreamProvider<List<CreditCard>>(
  (ref) => ref.watch(ledgerProvider).watchCards(),
);

final fundsProvider = StreamProvider<List<Fund>>((ref) => ref.watch(ledgerProvider).watchFunds());

final stocksProvider = StreamProvider<List<Stock>>(
  (ref) => ref.watch(ledgerProvider).watchStocks(),
);

final loansProvider = StreamProvider<List<Loan>>((ref) => ref.watch(ledgerProvider).watchLoans());

final reviewProvider = StreamProvider<List<Entry>>(
  (ref) => ref.watch(ledgerProvider).watchReview(),
);

final recentEntriesProvider = StreamProvider<List<Entry>>(
  (ref) => ref.watch(ledgerProvider).watchEntries(limit: 6),
);

final monthEntriesProvider = StreamProvider.family<List<Entry>, YearMonth>(
  (ref, m) => ref.watch(ledgerProvider).watchEntries(from: m.firstDay, to: m.next.firstDay),
);

final entryProvider = StreamProvider.family<Entry?, int>(
  (ref, id) => ref.watch(ledgerProvider).watchEntry(id),
);

/// Entries of the 12 months ending with the given month (for the report).
final yearEntriesProvider = StreamProvider.family<List<Entry>, YearMonth>((ref, last) {
  var first = last;
  for (var i = 1; i < 12; i++) {
    first = first.previous;
  }
  return ref.watch(ledgerProvider).watchEntries(from: first.firstDay, to: last.next.firstDay);
});

final holderEntriesProvider = StreamProvider.family<List<Entry>, HolderRef>(
  (ref, h) => ref.watch(ledgerProvider).watchEntriesFor(h.type, h.id),
);

final autoSinceProvider = StreamProvider.family<List<Entry>, int>(
  (ref, afterId) => ref.watch(ledgerProvider).watchAutoSince(afterId),
);

final prefProvider = StreamProvider.family<String?, String>(
  (ref, key) => ref.watch(ledgerProvider).watchPref(key),
);

final planStoreProvider = Provider<PlanStore>((ref) => PlanStore(ref.watch(ledgerProvider)));

/// The plan saved for a month (null = none yet).
final planProvider = StreamProvider.family<MonthPlan?, YearMonth>(
  (ref, m) => ref.watch(planStoreProvider).watch(m),
);

/// The newest card statement read from SMS for a card.
final cardStatementProvider = Provider.family<CardStatement?, int>(
  (ref, cardId) =>
      CardStatement.fromJson(cardId, ref.watch(prefProvider('cardStatement.$cardId')).value),
);

/// When a bank or card was last set from a statement.
final lastStatementProvider = Provider.family<StatementMark?, HolderRef>(
  (ref, h) =>
      StatementMark.fromJson(ref.watch(prefProvider('statement.${h.type.id}.${h.id}')).value),
);

/// The three headline numbers plus card dues.
class Totals {
  const Totals({
    required this.cash,
    required this.mutualFunds,
    required this.mutualFundsInvested,
    required this.stocks,
    required this.stocksInvested,
    required this.monthlySip,
    required this.cardDues,
    required this.cardLimit,
    this.loanOutstanding = 0,
    this.monthlyEmi = 0,
  });

  /// 2 · Sum of all bank balances.
  final int cash;
  final int mutualFunds;
  final int mutualFundsInvested;
  final int stocks;
  final int stocksInvested;
  final int monthlySip;
  final int cardDues;
  final int cardLimit;

  /// Principal still owed on open loans (not subtracted from [total]).
  final int loanOutstanding;
  final int monthlyEmi;

  /// 1 · Stocks + mutual funds (current value where known).
  int get investments => mutualFunds + stocks;
  int get invested => mutualFundsInvested + stocksInvested;

  /// 3 · Investments + cash.
  int get total => investments + cash;

  int get cardAvailable => cardLimit - cardDues;
}

final totalsProvider = Provider<Totals?>((ref) {
  final banks = ref.watch(banksProvider).value;
  final cards = ref.watch(cardsProvider).value;
  final funds = ref.watch(fundsProvider).value;
  final stocks = ref.watch(stocksProvider).value;
  final loans = (ref.watch(loansProvider).value ?? const <Loan>[]).where((l) => !l.closed);
  if (banks == null || cards == null || funds == null || stocks == null) return null;
  int sum<T>(Iterable<T> xs, int Function(T) f) => xs.fold(0, (a, x) => a + f(x));
  return Totals(
    cash: sum(banks, (b) => b.balance),
    mutualFunds: sum(funds, (f) => f.currentValue ?? f.invested),
    mutualFundsInvested: sum(funds, (f) => f.invested),
    stocks: sum(stocks, (s) => s.currentValue ?? s.invested),
    stocksInvested: sum(stocks, (s) => s.invested),
    monthlySip: sum(funds, (f) => f.sip),
    cardDues: sum(cards, (c) => c.spent),
    cardLimit: sum(cards, (c) => c.creditLimit),
    loanOutstanding: sum(loans, (l) => l.outstanding),
    monthlyEmi: sum(loans, (l) => l.emi),
  );
});

/// Minutes between automatic checks for new payments while the app is
/// open (0 = off). Default 5.
final autoRefreshMinutesProvider = Provider<int>(
  (ref) => int.tryParse(ref.watch(prefProvider('autoRefreshMin')).value ?? '') ?? 5,
);

/// Whether the vault / app lock is on (default on).
final appLockProvider = Provider<bool>((ref) => ref.watch(prefProvider('appLock')).value != 'off');
