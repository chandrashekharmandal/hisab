import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'database.g.dart';

// All money columns are whole paise (int). Everything lives on the phone in
// app-private storage; nothing is ever sent anywhere.

/// A bank account. [balance] is what the bank would show right now.
class Banks extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get accountNumber => text().withDefault(const Constant(''))();
  TextColumn get ifsc => text().nullable()();
  IntColumn get balance => integer().withDefault(const Constant(0))();

  /// The balance was correct at this moment (epoch millis). SMS from before
  /// it are already included and are recorded as history only.
  IntColumn get balanceAsOf => integer()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

/// A credit card. The full number and CVV are not stored here; they live in
/// the platform keystore (see `CardSecrets`).
class CreditCards extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();

  /// Issuing bank, e.g. "HDFC Bank".
  TextColumn get issuer => text().withDefault(const Constant(''))();

  /// visa · mastercard · rupay · amex · jcb · diners · other
  TextColumn get network => text().withDefault(const Constant('other'))();
  TextColumn get last4 => text().withDefault(const Constant(''))();
  IntColumn get creditLimit => integer().withDefault(const Constant(0))();

  /// Current unpaid spends (outstanding).
  IntColumn get spent => integer().withDefault(const Constant(0))();

  /// `MM/YY`.
  TextColumn get expiry => text().withDefault(const Constant(''))();

  /// Day of month the bill is due, if known.
  IntColumn get dueDay => integer().nullable()();
  IntColumn get spentAsOf => integer()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

class Funds extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  IntColumn get invested => integer().withDefault(const Constant(0))();

  /// Current market value, if the user tracks it. Null → [invested].
  IntColumn get currentValue => integer().nullable()();
  IntColumn get sip => integer().withDefault(const Constant(0))();

  /// Day of month the SIP is debited. When set, the SIP is added to
  /// [invested] automatically once a month.
  IntColumn get sipDay => integer().nullable()();

  /// `YYYY-MM` of the last SIP added automatically or by hand.
  TextColumn get lastSipMonth => text().nullable()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

class Stocks extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  IntColumn get invested => integer().withDefault(const Constant(0))();
  IntColumn get currentValue => integer().nullable()();
  IntColumn get quantity => integer().nullable()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

/// A loan you have taken. [outstanding] is the principal still owed.
class Loans extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get lender => text().withDefault(const Constant(''))();
  TextColumn get accountNumber => text().withDefault(const Constant(''))();

  /// home · car · personal · education · gold · business · other
  TextColumn get type => text().withDefault(const Constant('personal'))();
  IntColumn get principal => integer()();
  IntColumn get outstanding => integer()();

  /// Annual interest rate in hundredths of a percent: 10.50% → 1050.
  IntColumn get rateBps => integer()();
  IntColumn get tenureMonths => integer()();
  IntColumn get emi => integer()();
  IntColumn get startDate => integer()();

  /// Day of month the EMI is debited.
  IntColumn get emiDay => integer().nullable()();

  /// `YYYY-MM` of the last EMI recorded.
  TextColumn get lastEmiMonth => text().nullable()();
  BoolColumn get closed => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
}

/// One money movement. Its effect on balances is `from -= amount`,
/// `to += amount`, where for a card "+" means the dues go down.
class Entries extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// spend · income · cardBill · transfer · invest
  TextColumn get kind => text()();
  IntColumn get amount => integer()();

  /// bank · card · fund · stock (null = outside the app, e.g. salary payer).
  TextColumn get fromType => text().nullable()();
  IntColumn get fromId => integer().nullable()();
  TextColumn get toType => text().nullable()();
  IntColumn get toId => integer().nullable()();
  TextColumn get category => text()();
  TextColumn get merchant => text().nullable()();
  TextColumn get note => text().nullable()();
  IntColumn get at => integer()();

  /// The same payment was also seen from the other source (SMS vs app
  /// notification) and was not counted twice.
  BoolColumn get twinned => boolean().withDefault(const Constant(false))();

  /// Other sources this payment was also seen from, comma-separated
  /// (e.g. "notif,wa"), so a third copy is recognised too.
  TextColumn get seenVia => text().withDefault(const Constant(''))();

  /// UPI / bank reference number from the SMS or notification. The same
  /// reference twice is always the same payment.
  TextColumn get ref => text().nullable()();

  /// The app this was spent in (`lib/data/apps.dart` id), decided when the
  /// message was read from its full text, or set by you. `-` = not an app.
  TextColumn get app => text().nullable()();

  /// Hash of the SMS this came from, to find it again on a re-scan.
  TextColumn get msgHash => text().nullable()();

  /// For a loan EMI: the interest part (only the rest reduces the loan).
  IntColumn get interest => integer().nullable()();

  /// manual · sms · notif (payment apps) · app (shopping/food/travel apps) ·
  /// wa (WhatsApp) · sip
  TextColumn get source => text().withDefault(const Constant('manual'))();

  /// Balances were changed by this entry (and are restored on delete).
  BoolColumn get applied => boolean().withDefault(const Constant(true))();

  /// Captured from SMS but no account matched yet.
  BoolColumn get needsReview => boolean().withDefault(const Constant(false))();
}

// ---------------------------------------------------------------- split

/// Someone you split with. Exactly one row has [isMe] (you).
@DataClassName('Person')
class People extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get phone => text().withDefault(const Constant(''))();
  TextColumn get note => text().nullable()();
  BoolColumn get isMe => boolean().withDefault(const Constant(false))();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
}

@DataClassName('SplitGroup')
class SplitGroups extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();

  /// trip · home · couple · friends · work · other
  TextColumn get kind => text().withDefault(const Constant('other'))();

  /// Suggest the fewest payments to settle the group.
  BoolColumn get simplify => boolean().withDefault(const Constant(true))();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  IntColumn get createdAt => integer()();
}

@DataClassName('GroupMember')
class GroupMembers extends Table {
  IntColumn get groupId => integer()();
  IntColumn get personId => integer()();

  @override
  Set<Column<Object>> get primaryKey => {groupId, personId};
}

/// An expense, a settle-up payment, or money lent/borrowed.
@DataClassName('SplitBill')
class SplitBills extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get groupId => integer().nullable()();

  /// expense · payment · lend
  TextColumn get kind => text()();
  TextColumn get title => text()();
  IntColumn get amount => integer()();
  TextColumn get category => text().withDefault(const Constant('other'))();

  /// equal · exact · percent · shares · adjust
  TextColumn get method => text().withDefault(const Constant('equal'))();
  IntColumn get at => integer()();
  TextColumn get note => text().nullable()();

  /// For money lent/borrowed: when it should be returned.
  IntColumn get dueAt => integer().nullable()();

  /// The entry in your own accounts this created, if any.
  IntColumn get entryId => integer().nullable()();
}

/// Who paid what and who owes what on one bill.
@DataClassName('SplitShare')
class SplitShares extends Table {
  IntColumn get billId => integer()();
  IntColumn get personId => integer()();
  IntColumn get paid => integer().withDefault(const Constant(0))();
  IntColumn get owed => integer().withDefault(const Constant(0))();

  /// What was typed for the split method: exact paise, percent in
  /// hundredths, number of shares, or adjustment paise.
  IntColumn get input => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {billId, personId};
}

/// Hashes of every SMS already processed, so none is applied twice.
class SeenSms extends Table {
  TextColumn get hash => text()();
  IntColumn get at => integer()();

  @override
  Set<Column<Object>> get primaryKey => {hash};
}

class Prefs extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

@DriftDatabase(
  tables: [
    Banks,
    CreditCards,
    Funds,
    Stocks,
    Loans,
    Entries,
    SeenSms,
    Prefs,
    People,
    SplitGroups,
    GroupMembers,
    SplitBills,
    SplitShares,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _open());

  static QueryExecutor _open() => driftDatabase(name: 'hisab_local');

  @override
  int get schemaVersion => 7;

  Future<void> _addMe() =>
      into(people).insert(PeopleCompanion.insert(name: 'You', isMe: const Value(true)));

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await customStatement('CREATE INDEX entries_at ON entries (at DESC)');
      await _addMe();
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(loans);
        await m.addColumn(entries, entries.interest);
      }
      if (from < 3) {
        await m.addColumn(entries, entries.twinned);
      }
      if (from < 7) {
        await m.addColumn(entries, entries.app);
        await m.addColumn(entries, entries.msgHash);
      }
      if (from < 6) {
        await m.addColumn(entries, entries.ref);
      }
      if (from < 5) {
        await m.addColumn(entries, entries.seenVia);
      }
      if (from < 4) {
        await m.createTable(people);
        await m.createTable(splitGroups);
        await m.createTable(groupMembers);
        await m.createTable(splitBills);
        await m.createTable(splitShares);
        await _addMe();
      }
    },
  );
}
