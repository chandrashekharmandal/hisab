import 'dart:convert';

import 'package:drift/drift.dart';

import '../core/util/dates.dart';
import '../sms/parsed_sms.dart';
import '../sms/sms_parser_registry.dart';
import '../sms/sms_senders.dart';
import '../sms/statement_sms.dart';
import '../sms/tx_enums.dart';
import 'apps.dart';
import 'categories.dart';
import 'database.dart';

enum EntryKind {
  spend('spend', 'Spent'),
  income('income', 'Money added'),
  cardBill('cardBill', 'Card bill paid'),
  transfer('transfer', 'Transfer'),
  invest('invest', 'Invested'),
  loanEmi('loanEmi', 'Loan payment');

  const EntryKind(this.id, this.label);
  final String id;
  final String label;

  static EntryKind fromId(String? id) =>
      values.firstWhere((k) => k.id == id, orElse: () => EntryKind.spend);
}

/// Sources whose entries were captured automatically.
const autoSources = ['sms', 'notif', 'wa', 'app'];

/// What an entry's `from` / `to` side points at.
enum Holder {
  bank('bank'),
  card('card'),
  fund('fund'),
  stock('stock'),
  loan('loan');

  const Holder(this.id);
  final String id;

  static Holder? fromId(String? id) {
    for (final h in values) {
      if (h.id == id) return h;
    }
    return null;
  }
}

/// A reference to one account, card or investment.
typedef HolderRef = ({Holder type, int id});

enum SmsOutcome {
  /// Applied to a bank or card balance.
  applied,

  /// Older than the balance you entered, so kept as history only.
  history,

  /// No bank or card matched; waiting in "Needs review".
  needsReview,

  /// Already processed (same SMS, or the other leg of a card payment).
  duplicate,

  /// Not a completed transaction (OTP, promo, failed, …).
  ignored,
}

/// All writes go through here so balances and entries never disagree.
///
/// An entry moves [Entries.amount] from its `from` side to its `to` side:
/// a bank balance goes down/up, a card's dues go up/down, an investment's
/// invested amount goes down/up, a loan's outstanding goes up/down. For a
/// loan payment only `amount - interest` reaches the loan.
class Ledger {
  Ledger(this.db, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final AppDatabase db;
  final DateTime Function() _clock;

  DateTime get now => _clock();

  // ---------------------------------------------------------------- reads

  Stream<List<Bank>> watchBanks() =>
      (db.select(db.banks)..orderBy([
            (t) => OrderingTerm(expression: t.sortOrder),
            (t) => OrderingTerm(expression: t.id),
          ]))
          .watch();

  Stream<List<CreditCard>> watchCards() =>
      (db.select(db.creditCards)..orderBy([
            (t) => OrderingTerm(expression: t.sortOrder),
            (t) => OrderingTerm(expression: t.id),
          ]))
          .watch();

  Stream<List<Fund>> watchFunds() =>
      (db.select(db.funds)..orderBy([
            (t) => OrderingTerm(expression: t.sortOrder),
            (t) => OrderingTerm(expression: t.id),
          ]))
          .watch();

  Stream<List<Stock>> watchStocks() =>
      (db.select(db.stocks)..orderBy([
            (t) => OrderingTerm(expression: t.sortOrder),
            (t) => OrderingTerm(expression: t.id),
          ]))
          .watch();

  /// Entries in `[from, to)`, newest first. Review items are excluded.
  Stream<List<Entry>> watchEntries({DateTime? from, DateTime? to, int? limit}) {
    final q = db.select(db.entries)..where((e) => e.needsReview.equals(false));
    if (from != null) q.where((e) => e.at.isBiggerOrEqualValue(from.millisecondsSinceEpoch));
    if (to != null) q.where((e) => e.at.isSmallerThanValue(to.millisecondsSinceEpoch));
    q.orderBy([(e) => OrderingTerm.desc(e.at), (e) => OrderingTerm.desc(e.id)]);
    if (limit != null) q.limit(limit);
    return q.watch();
  }

  Stream<List<Entry>> watchEntriesFor(Holder type, int id) {
    final q = db.select(db.entries)
      ..where(
        (e) =>
            (e.fromType.equals(type.id) & e.fromId.equals(id)) |
            (e.toType.equals(type.id) & e.toId.equals(id)),
      )
      ..orderBy([(e) => OrderingTerm.desc(e.at), (e) => OrderingTerm.desc(e.id)]);
    return q.watch();
  }

  Stream<Entry?> watchEntry(int id) =>
      (db.select(db.entries)..where((e) => e.id.equals(id))).watchSingleOrNull();

  Stream<List<Entry>> watchReview() =>
      (db.select(db.entries)
            ..where((e) => e.needsReview.equals(true))
            ..orderBy([(e) => OrderingTerm.desc(e.at)]))
          .watch();

  Stream<List<Loan>> watchLoans() =>
      (db.select(db.loans)..orderBy([
            (t) => OrderingTerm(expression: t.closed),
            (t) => OrderingTerm(expression: t.sortOrder),
            (t) => OrderingTerm(expression: t.id),
          ]))
          .watch();

  Future<List<Bank>> banks() => db.select(db.banks).get();
  Future<List<CreditCard>> cards() => db.select(db.creditCards).get();

  // ---------------------------------------------------------------- entries

  /// Records a movement and updates balances (unless [applied] is false).
  Future<int> addEntry({
    required EntryKind kind,
    required int amount,
    HolderRef? from,
    HolderRef? to,
    required Category category,
    String? merchant,
    String? note,
    DateTime? at,
    String source = 'manual',
    bool applied = true,
    bool needsReview = false,
    int? interest,
    String? ref,
    String? via,
    String? app,
    String? msgHash,
  }) {
    if (amount <= 0) throw ArgumentError.value(amount, 'amount', 'must be positive');
    final int? split = interest == null || interest <= 0 ? null : interest.clamp(0, amount);
    return db.transaction(() async {
      final id = await db
          .into(db.entries)
          .insert(
            EntriesCompanion.insert(
              kind: kind.id,
              amount: amount,
              fromType: Value(from?.type.id),
              fromId: Value(from?.id),
              toType: Value(to?.type.id),
              toId: Value(to?.id),
              category: category.id,
              merchant: Value(_blankToNull(merchant)),
              note: Value(_blankToNull(note)),
              at: (at ?? now).millisecondsSinceEpoch,
              source: Value(source),
              applied: Value(applied && !needsReview),
              needsReview: Value(needsReview),
              interest: Value(split),
              ref: Value(ref),
              seenVia: Value(via ?? ''),
              app: Value(app),
              msgHash: Value(msgHash),
            ),
          );
      if (applied && !needsReview) {
        await _move(from, -amount);
        await _move(to, amount - (split ?? 0));
      }
      return id;
    });
  }

  /// Removes an entry and undoes its effect on balances.
  Future<void> deleteEntry(Entry e) => db.transaction(() async {
    if (e.applied) await _undo(e);
    await (db.delete(db.entries)..where((t) => t.id.equals(e.id))).go();
  });

  /// Replaces [old] with new values, undoing and re-applying balances.
  Future<void> updateEntry(
    Entry old, {
    required EntryKind kind,
    required int amount,
    HolderRef? from,
    HolderRef? to,
    required Category category,
    String? merchant,
    String? note,
    required DateTime at,
    int? interest,
  }) => db.transaction(() async {
    if (old.applied) await _undo(old);
    final int? split = interest == null || interest <= 0 ? null : interest.clamp(0, amount);
    // A manual edit always applies the new values.
    await (db.update(db.entries)..where((t) => t.id.equals(old.id))).write(
      EntriesCompanion(
        kind: Value(kind.id),
        amount: Value(amount),
        fromType: Value(from?.type.id),
        fromId: Value(from?.id),
        toType: Value(to?.type.id),
        toId: Value(to?.id),
        category: Value(category.id),
        merchant: Value(_blankToNull(merchant)),
        note: Value(_blankToNull(note)),
        at: Value(at.millisecondsSinceEpoch),
        applied: const Value(true),
        needsReview: const Value(false),
        interest: Value(split),
      ),
    );
    await _move(from, -amount);
    await _move(to, amount - (split ?? 0));
  });

  /// Assigns a captured SMS that matched nothing to [holder] and applies it
  /// (when it is newer than that holder's balance).
  ///
  /// [apply] overrides the automatic choice: true changes the balance, false
  /// only records the entry as history.
  Future<bool> resolveReview(Entry e, HolderRef holder, {bool? apply}) => db.transaction(() async {
    final debit = e.kind != EntryKind.income.id;
    final from = debit ? holder : null;
    final to = debit ? null : holder;
    final applyNow = apply ?? await suggestApply(e, holder);
    await (db.update(db.entries)..where((t) => t.id.equals(e.id))).write(
      EntriesCompanion(
        fromType: Value(from?.type.id),
        fromId: Value(from?.id),
        toType: Value(to?.type.id),
        toId: Value(to?.id),
        applied: Value(applyNow),
        needsReview: const Value(false),
      ),
    );
    if (applyNow) {
      await _move(from, -e.amount);
      await _move(to, e.amount);
    }
    return applyNow;
  });

  /// Review items older than every balance you set can't change a balance
  /// anyway: file them as history instead of asking. Returns how many.
  Future<int> fileOldReviewsAsHistory() async {
    final baselines = [
      for (final b in await banks()) b.balanceAsOf,
      for (final c in await cards()) c.spentAsOf,
    ];
    if (baselines.isEmpty) return 0;
    final earliest = baselines.reduce((x, y) => x < y ? x : y);
    return (db.update(db.entries)
          ..where((e) => e.needsReview.equals(true) & e.at.isSmallerThanValue(earliest)))
        .write(const EntriesCompanion(needsReview: Value(false), applied: Value(false)));
  }

  /// Whether a captured payment is newer than the balance you last set for
  /// [holder] (so applying it won't count it twice).
  Future<bool> suggestApply(Entry e, HolderRef holder) async {
    final asOf = await _asOf(holder);
    return asOf == null || e.at > asOf;
  }

  /// Sets a bank's balance to exactly [balance] as of now. Earlier entries
  /// that touched only this bank become history, so deleting them later
  /// can't move the corrected balance.
  Future<void> setBankBalance(int bankId, int balance) => db.transaction(() async {
    await (db.update(db.banks)..where((t) => t.id.equals(bankId))).write(
      BanksCompanion(balance: Value(balance), balanceAsOf: Value(now.millisecondsSinceEpoch)),
    );
    await db.customUpdate(
      'UPDATE entries SET applied = 0 WHERE applied = 1 AND ('
      "(from_type = 'bank' AND from_id = ?1 AND to_type IS NULL) OR "
      "(to_type = 'bank' AND to_id = ?1 AND from_type IS NULL))",
      variables: [Variable.withInt(bankId)],
      updates: {db.entries},
    );
  });

  Future<void> _undo(Entry e) async {
    await _move(_ref(e.fromType, e.fromId), e.amount);
    await _move(_ref(e.toType, e.toId), -(e.amount - (e.interest ?? 0)));
  }

  static HolderRef? _ref(String? type, int? id) {
    final h = Holder.fromId(type);
    return h == null || id == null ? null : (type: h, id: id);
  }

  /// `+delta` means money flows into [ref].
  Future<void> _move(HolderRef? ref, int delta) async {
    if (ref == null || delta == 0) return;
    switch (ref.type) {
      case Holder.bank:
        await db.customUpdate(
          'UPDATE banks SET balance = balance + ? WHERE id = ?',
          variables: [Variable.withInt(delta), Variable.withInt(ref.id)],
          updates: {db.banks},
        );
      case Holder.card:
        await db.customUpdate(
          'UPDATE credit_cards SET spent = spent - ? WHERE id = ?',
          variables: [Variable.withInt(delta), Variable.withInt(ref.id)],
          updates: {db.creditCards},
        );
      case Holder.fund:
        await db.customUpdate(
          'UPDATE funds SET invested = invested + ?, current_value = CASE WHEN current_value IS NULL '
          'THEN NULL ELSE current_value + ? END WHERE id = ?',
          variables: [Variable.withInt(delta), Variable.withInt(delta), Variable.withInt(ref.id)],
          updates: {db.funds},
        );
      case Holder.stock:
        await db.customUpdate(
          'UPDATE stocks SET invested = invested + ?, current_value = CASE WHEN current_value IS NULL '
          'THEN NULL ELSE current_value + ? END WHERE id = ?',
          variables: [Variable.withInt(delta), Variable.withInt(delta), Variable.withInt(ref.id)],
          updates: {db.stocks},
        );
      case Holder.loan:
        // Paying into a loan lowers what you owe.
        await db.customUpdate(
          'UPDATE loans SET outstanding = outstanding - ? WHERE id = ?',
          variables: [Variable.withInt(delta), Variable.withInt(ref.id)],
          updates: {db.loans},
        );
    }
  }

  Future<int?> _asOf(HolderRef ref) async {
    switch (ref.type) {
      case Holder.bank:
        final b = await (db.select(db.banks)..where((t) => t.id.equals(ref.id))).getSingleOrNull();
        return b?.balanceAsOf;
      case Holder.card:
        final c = await (db.select(
          db.creditCards,
        )..where((t) => t.id.equals(ref.id))).getSingleOrNull();
        return c?.spentAsOf;
      case Holder.fund:
      case Holder.stock:
      case Holder.loan:
        return null;
    }
  }

  // ---------------------------------------------------------------- SMS

  /// Turns one captured bank SMS into an entry. Safe to call twice for the
  /// same SMS: the second call returns [SmsOutcome.duplicate].
  ///
  /// [source] is `sms` or `notif`. [fallback] is used when the message names
  /// no account (e.g. "GPay → Axis Bank" from settings).
  Future<SmsOutcome> captureSms(
    CapturedSms sms, {
    String source = 'sms',
    HolderRef? fallback,
  }) async {
    final p = sms.parsed;
    if (p == null) return SmsOutcome.ignored;
    final hash = sms.hash;
    return db.transaction(() async {
      final seen = await (db.select(
        db.seenSms,
      )..where((t) => t.hash.equals(hash))).getSingleOrNull();
      if (seen != null) {
        await _tagFromCopy(sms, p, hash, source);
        return SmsOutcome.duplicate;
      }
      await db
          .into(db.seenSms)
          .insert(SeenSmsCompanion.insert(hash: hash, at: now.millisecondsSinceEpoch));
      return _applySms(sms, p, source, fallback);
    });
  }

  Future<SmsOutcome> _applySms(
    CapturedSms sms,
    ParsedSms p,
    String source,
    HolderRef? fallback,
  ) async {
    final banks = await this.banks();
    final cards = await this.cards();
    final at = _smsTime(sms, p);
    final validFallback = switch (fallback?.type) {
      Holder.bank => banks.any((b) => b.id == fallback!.id) ? fallback : null,
      Holder.card => cards.any((c) => c.id == fallback!.id) ? fallback : null,
      _ => null,
    };
    final matched = matchHolder(p, sms.sender, banks, cards) ?? validFallback;
    final guessed = matched != null && matchHolder(p, sms.sender, banks, cards) == null;
    final merchant = p.merchant;
    final debit = p.direction == TxDirection.debit;
    final app = classifyApp(
      merchant: merchant,
      text: sms.body,
      package: source == 'app' && sms.sender.startsWith('NOTIF:') ? sms.sender.substring(6) : null,
      rules: await appRules(),
    );
    final msgHash = source == 'sms' ? sms.hash : null;

    // Decide kind and category.
    var kind = debit ? EntryKind.spend : EntryKind.income;
    var category = debit && app != null ? app.category : guessCategory(merchant, credit: !debit);
    HolderRef? counterpart;
    if (debit) {
      switch (p.transactionType) {
        case TxType.cardPayment:
          kind = EntryKind.cardBill;
          category = Category.cardBill;
          final l4 = p.counterpartyLastFour;
          if (l4 != null) {
            final c = cards.where((c) => c.last4.isNotEmpty && c.last4.endsWith(l4));
            if (c.length == 1) counterpart = (type: Holder.card, id: c.first.id);
          }
        case TxType.investment:
          kind = EntryKind.invest;
          category = Category.investment;
        case TxType.atmWithdrawal:
          category = Category.cash;
        default:
          break;
      }
    } else {
      if (p.transactionType == TxType.refund) {
        category = Category.refund;
      } else if (p.transactionType == TxType.income && category == Category.received) {
        category = Category.salary;
      }
      if (matched?.type == Holder.card && p.transactionType != TxType.refund) {
        kind = EntryKind.cardBill;
        category = Category.cardBill;
      }
    }
    // The sector you gave this merchant before wins over the guess.
    if (merchant != null && (kind == EntryKind.spend || kind == EntryKind.income)) {
      final ruled = (await categoryRules())[merchantKey(merchant)];
      if (ruled != null) category = Category.fromId(ruled);
    }

    // ---- duplicates -------------------------------------------------
    // One payment can arrive as a bank SMS, one or more app notifications
    // and WhatsApp messages, and you may also have entered it yourself.
    final key = source == 'wa'
        ? 'wa:${sms.body.split('\n').first.trim().toLowerCase()}'
        : senderKey(sms.sender, source);
    final ref = _cleanRef(p.referenceNumber);
    final explicit = matchHolder(p, sms.sender, banks, cards);
    final twin = await findTwin(
      amount: p.amount.paise,
      debit: debit,
      at: at,
      key: key,
      ref: ref,
      // A default account (GPay → Axis) is a guess; don't let it block a match.
      holder: explicit,
      app: detectApp(merchant),
    );
    if (twin != null) {
      await _mergeInto(
        twin,
        key: key,
        ref: ref,
        merchant: merchant,
        app: app?.id,
        msgHash: msgHash,
      );
      if (explicit != null) await _fixGuessedAccount(twin, explicit, debit: debit);
      final account = explicit ?? matched;
      final appOnly = twin.source == 'app' && !twin.applied && !twin.needsReview;
      if (account != null && !twin.needsReview) {
        await _attachAccount(twin, account, at: at, debit: debit);
      } else if (account == null && appOnly && source != 'app') {
        // A real payment for an app order, but which account? Ask.
        await (db.update(db.entries)..where((t) => t.id.equals(twin.id))).write(
          const EntriesCompanion(needsReview: Value(true)),
        );
      }
      if (twin.needsReview && matched != null) await resolveReview(twin, matched);
      return SmsOutcome.duplicate;
    }

    // A SIP debit SMS for an instalment Hisab already added to the fund.
    if (kind == EntryKind.invest && matched?.type == Holder.bank) {
      final sip = await _findSipFor(p.amount.paise, at);
      if (sip != null) {
        final asOf = await _asOf(matched!);
        final apply = asOf == null || at.millisecondsSinceEpoch > asOf;
        await (db.update(db.entries)..where((t) => t.id.equals(sip.id))).write(
          EntriesCompanion(
            fromType: Value(matched.type.id),
            fromId: Value(matched.id),
            seenVia: Value(_addVia(sip.seenVia, key)),
            ref: Value(sip.ref ?? ref),
          ),
        );
        if (sip.applied && apply) await _move(matched, -p.amount.paise);
        return SmsOutcome.duplicate;
      }
    }

    // An app's own order notification with no payment message (yet): keep it
    // for App Spends without touching any balance. The bank SMS / UPI
    // notification, if it comes, attaches the account (see _attachAccount).
    if (source == 'app') {
      await addEntry(
        kind: kind,
        amount: p.amount.paise,
        category: category,
        merchant: merchant,
        at: at,
        source: source,
        applied: false,
        ref: ref,
        via: key,
        app: app?.id,
        msgHash: msgHash,
      );
      return SmsOutcome.history;
    }

    // Older than every balance you set (e.g. "Import past SMS"): history for
    // App Spends and Activity, without asking which account.
    if (matched == null) {
      final baselines = [for (final b in banks) b.balanceAsOf, for (final c in cards) c.spentAsOf];
      final earliest = baselines.isEmpty ? null : baselines.reduce((x, y) => x < y ? x : y);
      if (earliest != null && at.millisecondsSinceEpoch < earliest) {
        await addEntry(
          kind: kind,
          amount: p.amount.paise,
          category: category,
          merchant: merchant,
          at: at,
          source: source,
          applied: false,
          ref: ref,
          via: key,
          app: app?.id,
          msgHash: msgHash,
        );
        return SmsOutcome.history;
      }
    }

    if (matched == null) {
      await addEntry(
        kind: kind,
        amount: p.amount.paise,
        category: category,
        merchant: merchant,
        at: at,
        source: source,
        needsReview: true,
        ref: ref,
        via: key,
        app: app?.id,
        msgHash: msgHash,
      );
      return SmsOutcome.needsReview;
    }

    // Card payments come as two SMS (bank debit + card credit). Merge them.
    if (kind == EntryKind.cardBill) {
      final cardSide = debit ? counterpart : matched;
      final bankSide = debit ? matched : null;
      if (cardSide != null) {
        final other = await _findOtherLeg(cardSide.id, p.amount.paise, at, bankLeg: debit);
        if (other != null) {
          if (debit && bankSide != null) {
            // The card's credit SMS came first; add the bank side to it.
            final asOf = await _asOf(bankSide);
            await (db.update(db.entries)..where((t) => t.id.equals(other.id))).write(
              EntriesCompanion(fromType: Value(bankSide.type.id), fromId: Value(bankSide.id)),
            );
            if (other.applied && (asOf == null || at.millisecondsSinceEpoch > asOf)) {
              await _move(bankSide, -p.amount.paise);
            }
          }
          return SmsOutcome.duplicate;
        }
      }
    }

    final from = debit ? matched : null;
    var to = debit ? counterpart : matched;
    final asOf = await _asOf(matched);
    final apply = asOf == null || at.millisecondsSinceEpoch > asOf;
    if (apply && to != null && to != matched) {
      // Don't touch a card whose dues were entered after this SMS.
      final toAsOf = await _asOf(to);
      if (toAsOf != null && at.millisecondsSinceEpoch <= toAsOf) to = null;
    }
    await addEntry(
      kind: kind,
      amount: p.amount.paise,
      from: from,
      to: to,
      category: category,
      merchant: merchant,
      at: at,
      source: source,
      applied: apply,
      ref: ref,
      via: guessed ? '$key,$guessMark' : key,
      app: app?.id,
      msgHash: msgHash,
    );
    // The bank's own balance figure wins over our running total.
    final avail = p.availableBalance;
    if (apply && matched.type == Holder.bank && avail != null) {
      await (db.update(
        db.banks,
      )..where((t) => t.id.equals(matched.id))).write(BanksCompanion(balance: Value(avail.paise)));
    }
    return apply ? SmsOutcome.applied : SmsOutcome.history;
  }

  /// Where a message came from, finer than [Entries.source]: the bank code
  /// for SMS, the app for notifications. Two messages from the *same* key
  /// are two payments; from different keys they may be one.
  static String senderKey(String sender, String source) {
    if (source == 'sms') return 'sms:${SmsSenders.normalize(sender)}';
    final pkg = sender.startsWith('NOTIF:') ? sender.substring(6) : sender;
    return '$source:$pkg';
  }

  /// In [Entries.seenVia]: the account came from a payment app's default,
  /// not from the message itself.
  static const guessMark = 'acct:guess';

  /// A later message names the real account: move the entry there.
  Future<void> _fixGuessedAccount(Entry e, HolderRef real, {required bool debit}) async {
    if (!e.seenVia.split(',').contains(guessMark)) return;
    final side = debit ? _ref(e.fromType, e.fromId) : _ref(e.toType, e.toId);
    if (side == real) return;
    if (e.applied && side != null) {
      await _move(side, debit ? e.amount : -e.amount);
      await _move(real, debit ? -e.amount : e.amount);
    }
    await (db.update(db.entries)..where((t) => t.id.equals(e.id))).write(
      EntriesCompanion(
        fromType: debit ? Value(real.type.id) : const Value.absent(),
        fromId: debit ? Value(real.id) : const Value.absent(),
        toType: debit ? const Value.absent() : Value(real.type.id),
        toId: debit ? const Value.absent() : Value(real.id),
        seenVia: Value(
          (await (db.select(db.entries)..where((t) => t.id.equals(e.id))).getSingle()).seenVia
              .split(',')
              .where((k) => k != guessMark)
              .join(','),
        ),
      ),
    );
  }

  /// The entry had no bank/card on this side (e.g. an auto SIP, or "not
  /// from my banks"); the message says which one paid, so attach it.
  Future<void> _attachAccount(
    Entry e,
    HolderRef real, {
    required DateTime at,
    required bool debit,
  }) async {
    final side = debit ? _ref(e.fromType, e.fromId) : _ref(e.toType, e.toId);
    if (side != null) return;
    final asOf = await _asOf(real);
    final newer = asOf == null || at.millisecondsSinceEpoch > asOf;
    // An app-only order (no balance effect yet) becomes the real payment.
    final appOnly = e.source == 'app' && !e.applied;
    await (db.update(db.entries)..where((t) => t.id.equals(e.id))).write(
      EntriesCompanion(
        fromType: debit ? Value(real.type.id) : const Value.absent(),
        fromId: debit ? Value(real.id) : const Value.absent(),
        toType: debit ? const Value.absent() : Value(real.type.id),
        toId: debit ? const Value.absent() : Value(real.id),
        applied: appOnly && newer ? const Value(true) : const Value.absent(),
      ),
    );
    if ((e.applied || appOnly) && newer) {
      await _move(real, debit ? -e.amount : e.amount);
    }
  }

  static String? _cleanRef(String? ref) {
    final r = ref?.replaceAll(RegExp(r'\D'), '');
    return r == null || r.length < 6 ? null : r;
  }

  static String _addVia(String via, String key) =>
      {...via.split(',').where((x) => x.isNotEmpty), key}.join(',');

  Future<void> _mergeInto(
    Entry e, {
    required String key,
    String? ref,
    String? merchant,
    String? app,
    String? msgHash,
  }) => (db.update(db.entries)..where((t) => t.id.equals(e.id))).write(
    EntriesCompanion(
      twinned: const Value(true),
      app: e.app == null && app != null ? Value(app) : const Value.absent(),
      msgHash: e.msgHash == null && msgHash != null ? Value(msgHash) : const Value.absent(),
      category: e.app == null && app != null && e.source != 'manual' && isDebitEntry(e)
          ? Value((appById(app)?.category ?? Category.other).id)
          : const Value.absent(),
      seenVia: Value(_addVia(e.seenVia, key)),
      ref: e.ref == null && ref != null ? Value(ref) : const Value.absent(),
      merchant: e.merchant == null && merchant != null ? Value(merchant) : const Value.absent(),
    ),
  );

  static bool isDebitEntry(Entry e) =>
      !(e.kind == EntryKind.income.id ||
          (e.kind == EntryKind.cardBill.id && e.fromType == null && !e.needsReview));

  /// An existing entry that is the same payment, or null. Matches, in order:
  /// the same reference number; an automatic entry from a different sender
  /// within 30 minutes; or one you entered yourself (manual, split, loan,
  /// SIP) within 6 hours. Amount and direction must match, and the account
  /// too when both are known.
  Future<Entry?> findTwin({
    required int amount,
    required bool debit,
    required DateTime at,
    required String key,
    String? ref,
    HolderRef? holder,
    SpendApp? app,
  }) async {
    if (ref != null) {
      final byRef = await (db.select(db.entries)..where((e) => e.ref.equals(ref))).get();
      for (final e in byRef) {
        if (e.amount == amount) return e;
      }
    }
    const auto = Duration(minutes: 30);
    const mine = Duration(hours: 6);
    final found =
        await (db.select(db.entries)
              ..where(
                (e) =>
                    e.amount.equals(amount) &
                    e.at.isBetweenValues(
                      at.subtract(mine).millisecondsSinceEpoch,
                      at.add(mine).millisecondsSinceEpoch,
                    ),
              )
              ..orderBy([(e) => OrderingTerm.asc(e.at)]))
            .get();
    for (final e in found) {
      if (isDebitEntry(e) != debit) continue;
      final side = debit ? _ref(e.fromType, e.fromId) : _ref(e.toType, e.toId);
      final sideGuessed = e.seenVia.split(',').contains(guessMark);
      if (holder != null && side != null && side != holder && !sideGuessed) continue;
      final gap = (e.at - at.millisecondsSinceEpoch).abs();
      if (autoSources.contains(e.source)) {
        if (gap > auto.inMilliseconds) continue;
        final keys = e.seenVia.split(',').where((x) => x.isNotEmpty && x != guessMark).toSet();
        // Two messages from the same sender are two payments — except
        // WhatsApp, where one order gets "placed" and "delivered" messages.
        final sameApp = app != null && (e.app == app.id || detectApp(e.merchant)?.id == app.id);
        final multiMessage = key.startsWith('wa:') || key.startsWith('app:');
        if (keys.contains(key) && !(multiMessage && sameApp)) continue;
        if (keys.isEmpty && e.source == key.split(':').first && !sameApp) continue;
        return e;
      }
      // Entered by you (or by a split / loan / SIP): one SMS confirms it once.
      if (e.seenVia.split(',').any((k) => k.startsWith('sms:')) && key.startsWith('sms:')) {
        continue;
      }
      return e;
    }
    return null;
  }

  /// An automatic SIP instalment (added to a fund, no bank yet) that a SIP
  /// debit SMS of [amount] around [at] belongs to.
  Future<Entry?> _findSipFor(int amount, DateTime at) async {
    const window = Duration(days: 5);
    final rows =
        await (db.select(db.entries)..where(
              (e) =>
                  e.source.equals('sip') &
                  e.fromType.isNull() &
                  e.amount.equals(amount) &
                  e.at.isBetweenValues(
                    at.subtract(window).millisecondsSinceEpoch,
                    at.add(window).millisecondsSinceEpoch,
                  ),
            ))
            .get();
    return rows.firstOrNull;
  }

  /// Possible duplicates already in your Activity (last 180 days), oldest
  /// first, skipping pairs you said are fine.
  Future<List<(Entry, Entry)>> suspectedDuplicates() async {
    final since = now.subtract(const Duration(days: 180)).millisecondsSinceEpoch;
    final rows =
        await (db.select(db.entries)
              ..where((e) => e.at.isBiggerOrEqualValue(since) & e.needsReview.equals(false))
              ..orderBy([(e) => OrderingTerm.asc(e.at)]))
            .get();
    final ok = ((await pref('notDuplicates')) ?? '').split(',').toSet();
    final out = <(Entry, Entry)>[];
    final used = <int>{};
    for (var i = 0; i < rows.length; i++) {
      final a = rows[i];
      if (used.contains(a.id) || a.source == 'sip') continue;
      for (var j = i + 1; j < rows.length; j++) {
        final b = rows[j];
        if (b.at - a.at > const Duration(hours: 6).inMilliseconds) break;
        if (used.contains(b.id) || b.amount != a.amount || b.source == 'sip') continue;
        if (isDebitEntry(a) != isDebitEntry(b) || a.kind != b.kind) continue;
        if (ok.contains('${a.id}-${b.id}')) continue;
        final sa = isDebitEntry(a) ? _ref(a.fromType, a.fromId) : _ref(a.toType, a.toId);
        final sb = isDebitEntry(b) ? _ref(b.fromType, b.fromId) : _ref(b.toType, b.toId);
        if (sa != null && sb != null && sa != sb) continue;
        final sameRef = a.ref != null && a.ref == b.ref;
        final bothAuto = autoSources.contains(a.source) && autoSources.contains(b.source);
        final close = (b.at - a.at) <= const Duration(minutes: 30).inMilliseconds;
        // Same sender twice is normally two real payments.
        final sameSender =
            bothAuto &&
            a.seenVia.isNotEmpty &&
            a.seenVia.split(',').toSet().intersection(b.seenVia.split(',').toSet()).isNotEmpty;
        if (sameRef || (close && !sameSender) || (!bothAuto && !sameSender)) {
          out.add((a, b));
          used
            ..add(a.id)
            ..add(b.id);
          break;
        }
      }
    }
    return out;
  }

  /// An entry with the same amount and direction within 12 hours of [at]
  /// (same account when both are known), to warn before adding by hand.
  Future<Entry?> findSimilar({
    required int amount,
    required bool debit,
    required DateTime at,
    HolderRef? holder,
  }) async {
    const window = Duration(hours: 12);
    final rows =
        await (db.select(db.entries)..where(
              (e) =>
                  e.amount.equals(amount) &
                  e.at.isBetweenValues(
                    at.subtract(window).millisecondsSinceEpoch,
                    at.add(window).millisecondsSinceEpoch,
                  ),
            ))
            .get();
    for (final e in rows) {
      if (isDebitEntry(e) != debit) continue;
      final side = debit ? _ref(e.fromType, e.fromId) : _ref(e.toType, e.toId);
      if (holder != null && side != null && side != holder) continue;
      return e;
    }
    return null;
  }

  /// Remembers that [a] and [b] are two real payments.
  Future<void> markNotDuplicate(Entry a, Entry b) async {
    final cur = (await pref('notDuplicates')) ?? '';
    await setPref('notDuplicates', cur.isEmpty ? '${a.id}-${b.id}' : '$cur,${a.id}-${b.id}');
  }

  Future<void> setCardExpiry(int cardId, String expiry) => (db.update(
    db.creditCards,
  )..where((t) => t.id.equals(cardId))).write(CreditCardsCompanion(expiry: Value(expiry)));

  /// Gives auto-captured spends at known apps (Swiggy, Zepto, Uber…) the
  /// app's category when they were left as "Other". Returns how many changed.
  Future<int> categorizeAppSpends() async {
    final rows =
        await (db.select(db.entries)..where(
              (e) => e.kind.equals(EntryKind.spend.id) & e.category.equals(Category.other.id),
            ))
            .get();
    var n = 0;
    for (final e in rows) {
      final app = detectApp(e.merchant) ?? detectApp(e.note);
      if (app == null) continue;
      await setCategory(e, app.category);
      n++;
    }
    return n;
  }

  /// Your "this merchant is that app" rules (merchant key → app id, `-` =
  /// not an app), learned from tagging payments by hand.
  Future<Map<String, String>> appRules() async {
    final raw = await pref('appRules');
    if (raw == null || raw.isEmpty) return const {};
    try {
      final m = jsonDecode(raw);
      return m is Map ? {for (final e in m.entries) '${e.key}': '${e.value}'} : const {};
    } on FormatException {
      return const {};
    }
  }

  /// Tags [e] with [appId] (`-` = not an app). With [learn], every other
  /// payment to the same merchant is tagged too, and future ones will be.
  /// Returns how many other entries were updated.
  Future<int> setEntryApp(Entry e, String appId, {bool learn = true}) => db.transaction(() async {
    final app = appById(appId);
    await (db.update(db.entries)..where((t) => t.id.equals(e.id))).write(
      EntriesCompanion(
        app: Value(appId),
        category: app != null && isDebitEntry(e) ? Value(app.category.id) : const Value.absent(),
      ),
    );
    final m = e.merchant;
    if (!learn || m == null || merchantKey(m).isEmpty) return 0;
    final key = merchantKey(m);
    final rules = {...await appRules(), key: appId};
    await setPref('appRules', jsonEncode(rules));
    final others = await (db.select(db.entries)..where((t) => t.id.isNotValue(e.id))).get();
    var n = 0;
    for (final o in others) {
      if (o.merchant == null || merchantKey(o.merchant!) != key || o.app == appId) continue;
      await (db.update(db.entries)..where((t) => t.id.equals(o.id))).write(
        EntriesCompanion(
          app: Value(appId),
          category: app != null && isDebitEntry(o) && o.source != 'manual'
              ? Value(app.category.id)
              : const Value.absent(),
        ),
      );
      n++;
    }
    return n;
  });

  /// A copy of an already-processed SMS (e.g. a re-scan of the inbox): use
  /// its full text to fill in the app on the entry it created.
  Future<void> _tagFromCopy(CapturedSms sms, ParsedSms p, String hash, String source) async {
    final app = classifyApp(merchant: p.merchant, text: sms.body, rules: await appRules());
    if (app == null) return;
    var e = await (db.select(db.entries)..where((t) => t.msgHash.equals(hash))).getSingleOrNull();
    if (e == null) {
      // Entries from before hashes were stored: find by reference, or by
      // amount and time.
      final ref = _cleanRef(p.referenceNumber);
      final at = _smsTime(sms, p).millisecondsSinceEpoch;
      final rows =
          await (db.select(db.entries)..where(
                (t) =>
                    t.amount.equals(p.amount.paise) &
                    t.at.isBetweenValues(at - 120000, at + 120000),
              ))
              .get();
      e = rows.where((x) => ref != null && x.ref == ref).firstOrNull ?? rows.firstOrNull;
    }
    if (e == null || e.app != null) return;
    await (db.update(db.entries)..where((t) => t.id.equals(e!.id))).write(
      EntriesCompanion(
        app: Value(app.id),
        msgHash: Value(hash),
        category: isDebitEntry(e) && e.source != 'manual' && e.category == Category.other.id
            ? Value(app.category.id)
            : const Value.absent(),
      ),
    );
  }

  /// Changes only the category of an entry (no balance effect).
  Future<void> setCategory(Entry e, Category c) => (db.update(
    db.entries,
  )..where((t) => t.id.equals(e.id))).write(EntriesCompanion(category: Value(c.id)));

  /// Your "this merchant is that sector" rules (merchant key → category id),
  /// learned from tagging payments by hand.
  Future<Map<String, String>> categoryRules() async => _jsonMap(await pref('categoryRules'));

  /// How many other entries of the same kind went to [e]'s merchant.
  Future<int> sameMerchantCount(Entry e) async {
    final m = e.merchant;
    if (m == null || merchantKey(m).isEmpty) return 0;
    final key = merchantKey(m);
    final rows = await (db.select(
      db.entries,
    )..where((t) => t.id.isNotValue(e.id) & t.kind.equals(e.kind) & t.merchant.isNotNull())).get();
    return rows.where((o) => merchantKey(o.merchant!) == key).length;
  }

  /// Puts [e] in sector [c]. With [learn], every other entry of the same
  /// kind to the same merchant moves too, and future SMS for it will be filed
  /// there. Returns how many other entries changed.
  Future<int> categorize(Entry e, Category c, {bool learn = true}) => db.transaction(() async {
    await setCategory(e, c);
    final m = e.merchant;
    if (!learn || m == null || merchantKey(m).isEmpty) return 0;
    final key = merchantKey(m);
    await setPref('categoryRules', jsonEncode({...await categoryRules(), key: c.id}));
    final others = await (db.select(
      db.entries,
    )..where((t) => t.id.isNotValue(e.id) & t.kind.equals(e.kind) & t.merchant.isNotNull())).get();
    var n = 0;
    for (final o in others) {
      if (o.category == c.id || merchantKey(o.merchant!) != key) continue;
      await setCategory(o, c);
      n++;
    }
    return n;
  });

  // ---------------------------------------------------------------- statements

  /// What [h]'s balance would be if it is set from a statement that closed
  /// at [closing] on [asOf], counting what was recorded after that.
  Future<StatementCheck> checkStatement(
    HolderRef h, {
    required int closing,
    required DateTime asOf,
  }) async {
    final ms = asOf.millisecondsSinceEpoch;
    final rows =
        await (db.select(db.entries)..where(
              (e) =>
                  e.needsReview.equals(false) &
                  e.at.isBiggerThanValue(ms) &
                  ((e.fromType.equals(h.type.id) & e.fromId.equals(h.id)) |
                      (e.toType.equals(h.type.id) & e.toId.equals(h.id))),
            ))
            .get();
    // Two-sided entries left unapplied stay out (the other side was never
    // moved either); one-sided ones are switched on by [applyStatement].
    final counted = rows.where((e) => e.applied || _onlyTouches(e, h)).toList();
    var up = 0;
    var down = 0;
    for (final e in counted) {
      final d = _effectOn(e, h);
      if (d > 0) up += d;
      if (d < 0) down -= d;
    }
    return StatementCheck(
      holder: h,
      closing: closing,
      asOf: asOf,
      added: up,
      removed: down,
      entries: counted.length,
      current: await _figureOf(h) ?? 0,
    );
  }

  /// Sets [h] (a bank or card) from a statement: the balance (or card dues)
  /// was [closing] at the end of [asOf]. Everything recorded after that is
  /// added on top; one-sided entries up to it become history, because the
  /// statement already includes them. SMS dated before [asOf] that arrive
  /// later are recorded as history too.
  Future<StatementCheck> applyStatement(
    HolderRef h, {
    required int closing,
    required DateTime asOf,
  }) => db.transaction(() async {
    final check = await checkStatement(h, closing: closing, asOf: asOf);
    final ms = asOf.millisecondsSinceEpoch;
    switch (h.type) {
      case Holder.bank:
        await (db.update(db.banks)..where((t) => t.id.equals(h.id))).write(
          BanksCompanion(balance: Value(check.newBalance), balanceAsOf: Value(ms)),
        );
      case Holder.card:
        await (db.update(db.creditCards)..where((t) => t.id.equals(h.id))).write(
          CreditCardsCompanion(spent: Value(check.newBalance), spentAsOf: Value(ms)),
        );
      case Holder.fund:
      case Holder.stock:
      case Holder.loan:
        throw ArgumentError.value(h.type, 'holder', 'statements are for banks and cards');
    }
    await db.customUpdate(
      'UPDATE entries SET applied = CASE WHEN at > ?3 THEN 1 ELSE 0 END '
      'WHERE needs_review = 0 AND ('
      '(from_type = ?1 AND from_id = ?2 AND to_type IS NULL) OR '
      '(to_type = ?1 AND to_id = ?2 AND from_type IS NULL))',
      variables: [Variable.withString(h.type.id), Variable.withInt(h.id), Variable.withInt(ms)],
      updates: {db.entries},
    );
    await setPref(
      'statement.${h.type.id}.${h.id}',
      jsonEncode({'closing': closing, 'asOf': ms, 'setAt': now.millisecondsSinceEpoch}),
    );
    return check;
  });

  /// The last statement you set [h] from, if any.
  Future<StatementMark?> lastStatement(HolderRef h) async =>
      StatementMark.fromJson(await pref('statement.${h.type.id}.${h.id}'));

  /// Remembers a card statement SMS for the card it names (the newest one
  /// wins). Returns false when no single card matches.
  Future<bool> recordCardStatement(StatementSms s, String sender) async {
    final l4 = s.lastFour;
    if (l4 == null || l4.isEmpty) return false;
    var hits = (await cards()).where((c) => c.last4.isNotEmpty && c.last4.endsWith(l4)).toList();
    if (hits.length > 1) {
      final inst = _bankKey(sender);
      final narrowed = hits.where((c) => _bankKey('${c.issuer} ${c.name}') == inst).toList();
      if (narrowed.isNotEmpty) hits = narrowed;
    }
    if (hits.length != 1) return false;
    final card = hits.first;
    final date = parseApiDate(s.statementDate) ?? now;
    final key = 'cardStatement.${card.id}';
    final old = CardStatement.fromJson(card.id, await pref(key));
    if (old != null && old.date.isAfter(date)) return true;
    await setPref(
      key,
      jsonEncode({
        'due': s.totalDue.paise,
        'min': s.minDue?.paise,
        'date': s.statementDate,
        'dueDate': s.dueDate,
      }),
    );
    return true;
  }

  /// The newest statement SMS seen for [cardId].
  Future<CardStatement?> cardStatement(int cardId) async =>
      CardStatement.fromJson(cardId, await pref('cardStatement.$cardId'));

  /// + raises a bank balance or a card's dues.
  static int _effectOn(Entry e, HolderRef h) {
    var d = 0;
    if (e.fromType == h.type.id && e.fromId == h.id) d -= e.amount;
    if (e.toType == h.type.id && e.toId == h.id) d += e.amount - (e.interest ?? 0);
    return h.type == Holder.card ? -d : d;
  }

  static bool _onlyTouches(Entry e, HolderRef h) {
    final from = _ref(e.fromType, e.fromId);
    final to = _ref(e.toType, e.toId);
    return (from == h && to == null) || (to == h && from == null);
  }

  /// A bank's balance or a card's dues.
  Future<int?> _figureOf(HolderRef h) async => switch (h.type) {
    Holder.bank => (await (db.select(
      db.banks,
    )..where((t) => t.id.equals(h.id))).getSingleOrNull())?.balance,
    Holder.card => (await (db.select(
      db.creditCards,
    )..where((t) => t.id.equals(h.id))).getSingleOrNull())?.spent,
    _ => null,
  };

  static Map<String, String> _jsonMap(String? raw) {
    if (raw == null || raw.isEmpty) return const {};
    try {
      final m = jsonDecode(raw);
      return m is Map ? {for (final e in m.entries) '${e.key}': '${e.value}'} : const {};
    } on FormatException {
      return const {};
    }
  }

  /// Auto-captured entries (SMS / notifications) with id above [afterId].
  Stream<List<Entry>> watchAutoSince(int afterId) =>
      (db.select(db.entries)
            ..where(
              (e) =>
                  e.id.isBiggerThanValue(afterId) &
                  e.source.isIn(autoSources) &
                  e.needsReview.equals(false),
            )
            ..orderBy([(e) => OrderingTerm.desc(e.at)]))
          .watch();

  Future<Entry?> _findOtherLeg(int cardId, int amount, DateTime at, {required bool bankLeg}) async {
    const window = Duration(days: 4);
    final q = db.select(db.entries)
      ..where(
        (e) =>
            e.kind.equals(EntryKind.cardBill.id) &
            e.toType.equals(Holder.card.id) &
            e.toId.equals(cardId) &
            e.amount.equals(amount) &
            e.at.isBetweenValues(
              at.subtract(window).millisecondsSinceEpoch,
              at.add(window).millisecondsSinceEpoch,
            ),
      );
    final found = await q.get();
    for (final e in found) {
      // Bank leg looks for a card-only entry, card leg for a bank-paid one.
      if (bankLeg ? e.fromType == null : e.fromType == Holder.bank.id) return e;
    }
    return null;
  }

  /// The SMS's own date, at the time it was received when that's the same day.
  static DateTime _smsTime(CapturedSms sms, ParsedSms p) {
    final d = parseApiDate(p.transactionDate);
    final r = sms.receivedAt;
    if (d == null || (d.year == r.year && d.month == r.month && d.day == r.day)) return r;
    return DateTime(d.year, d.month, d.day, 12);
  }

  /// Finds the bank account or card an SMS is about, by the last digits it
  /// prints. Ambiguous matches are narrowed by the bank's name.
  static HolderRef? matchHolder(
    ParsedSms p,
    String sender,
    List<Bank> banks,
    List<CreditCard> cards,
  ) {
    final l4 = p.lastFour;
    if (l4 == null || l4.isEmpty) return null;
    final bankHits = banks.where((b) => _digits(b.accountNumber).endsWith(l4)).toList();
    final cardHits = cards.where((c) => c.last4.isNotEmpty && c.last4.endsWith(l4)).toList();
    final s = sender.toUpperCase();
    final looksCard =
        p.paymentMethod == PaymentMethod.card ||
        s.contains('CC') ||
        s.contains('CRD') ||
        (p.merchant == null && cardHits.isNotEmpty && bankHits.isEmpty);

    List<T> narrow<T>(List<T> hits, String Function(T) name) {
      if (hits.length <= 1) return hits;
      final inst = _bankKey(p.institution ?? sender);
      final n = hits.where((h) => _bankKey(name(h)) == inst).toList();
      return n.isEmpty ? hits : n;
    }

    final b = narrow(bankHits, (x) => x.name);
    final c = narrow(cardHits, (x) => '${x.issuer} ${x.name}');
    HolderRef? pick(bool card) {
      if (card && c.length == 1) return (type: Holder.card, id: c.first.id);
      if (!card && b.length == 1) return (type: Holder.bank, id: b.first.id);
      return null;
    }

    return pick(looksCard) ?? pick(!looksCard);
  }

  static String _digits(String s) => s.replaceAll(RegExp(r'\D'), '');

  static String _bankKey(String s) {
    final t = s.toLowerCase();
    const keys = ['hdfc', 'icici', 'axis', 'kotak', 'airtel', 'yes', 'idfc', 'indus', 'pnb'];
    for (final k in keys) {
      if (t.contains(k)) return k;
    }
    if (RegExp(r'\bsbi\b|state bank').hasMatch(t)) return 'sbi';
    return t;
  }

  // ---------------------------------------------------------------- SIP

  /// Adds this month's SIP to every fund whose SIP day has passed. Each SIP
  /// is added at most once per month. Returns how many were added.
  Future<int> runAutoSip() async {
    final today = now;
    final month = YearMonth.of(today).toApi();
    final funds = await db.select(db.funds).get();
    var added = 0;
    for (final f in funds) {
      final day = f.sipDay;
      if (f.sip <= 0 || day == null || f.lastSipMonth == month) continue;
      final lastDay = DateTime(today.year, today.month + 1, 0).day;
      if (today.day < (day > lastDay ? lastDay : day)) continue;
      await markSipPaid(f, at: DateTime(today.year, today.month, day > lastDay ? lastDay : day, 9));
      added++;
    }
    return added;
  }

  /// Adds one SIP instalment to [f], optionally paid from a bank.
  Future<void> markSipPaid(Fund f, {HolderRef? fromBank, DateTime? at}) => db.transaction(() async {
    final when = at ?? now;
    // The bank's SIP debit SMS may already be in Activity (as "Invested",
    // with no fund). Attach it to this fund instead of adding a second entry.
    if (fromBank == null) {
      const window = Duration(days: 5);
      final sms =
          await (db.select(db.entries)..where(
                (e) =>
                    e.kind.equals(EntryKind.invest.id) &
                    e.toType.isNull() &
                    e.amount.equals(f.sip) &
                    e.source.isIn(autoSources) &
                    e.at.isBetweenValues(
                      when.subtract(window).millisecondsSinceEpoch,
                      when.add(window).millisecondsSinceEpoch,
                    ),
              ))
              .get();
      final e = sms.firstOrNull;
      if (e != null) {
        await (db.update(db.entries)..where((t) => t.id.equals(e.id))).write(
          EntriesCompanion(
            toType: const Value('fund'),
            toId: Value(f.id),
            merchant: Value(f.name),
            note: const Value('Monthly SIP'),
          ),
        );
        if (e.applied) await _move((type: Holder.fund, id: f.id), e.amount);
        await (db.update(db.funds)..where((t) => t.id.equals(f.id))).write(
          FundsCompanion(lastSipMonth: Value(YearMonth.of(when).toApi())),
        );
        return;
      }
    }
    await addEntry(
      kind: EntryKind.invest,
      amount: f.sip,
      from: fromBank,
      to: (type: Holder.fund, id: f.id),
      category: Category.investment,
      merchant: f.name,
      note: 'Monthly SIP',
      at: at,
      source: 'sip',
    );
    await (db.update(db.funds)..where((t) => t.id.equals(f.id))).write(
      FundsCompanion(lastSipMonth: Value(YearMonth.of(at ?? now).toApi())),
    );
  });

  // ---------------------------------------------------------------- holders

  Future<int> saveBank({
    int? id,
    required String name,
    required String accountNumber,
    String? ifsc,
    required int balance,
    bool balanceChanged = true,
  }) async {
    final c = BanksCompanion(
      name: Value(name.trim()),
      accountNumber: Value(accountNumber.trim()),
      ifsc: Value(_blankToNull(ifsc)),
      balance: Value(balance),
      balanceAsOf: balanceChanged || id == null
          ? Value(now.millisecondsSinceEpoch)
          : const Value.absent(),
    );
    if (id == null) return db.into(db.banks).insert(c);
    await (db.update(db.banks)..where((t) => t.id.equals(id))).write(c);
    return id;
  }

  Future<int> saveCard({
    int? id,
    required String name,
    required String issuer,
    required String network,
    required String last4,
    required int creditLimit,
    required int spent,
    required String expiry,
    int? dueDay,
    bool spentChanged = true,
  }) async {
    final c = CreditCardsCompanion(
      name: Value(name.trim()),
      issuer: Value(issuer.trim()),
      network: Value(network),
      last4: Value(last4),
      creditLimit: Value(creditLimit),
      spent: Value(spent),
      expiry: Value(expiry.trim()),
      dueDay: Value(dueDay),
      spentAsOf: spentChanged || id == null
          ? Value(now.millisecondsSinceEpoch)
          : const Value.absent(),
    );
    if (id == null) return db.into(db.creditCards).insert(c);
    await (db.update(db.creditCards)..where((t) => t.id.equals(id))).write(c);
    return id;
  }

  Future<int> saveFund({
    int? id,
    required String name,
    required int invested,
    int? currentValue,
    required int sip,
    int? sipDay,
  }) async {
    final c = FundsCompanion(
      name: Value(name.trim()),
      invested: Value(invested),
      currentValue: Value(currentValue),
      sip: Value(sip),
      sipDay: Value(sipDay),
    );
    if (id == null) {
      // A SIP day already passed this month is assumed paid (it is in the
      // invested amount you typed).
      final day = sipDay;
      final paid = day != null && now.day >= day;
      return db
          .into(db.funds)
          .insert(c.copyWith(lastSipMonth: Value(paid ? YearMonth.of(now).toApi() : null)));
    }
    // Setting a SIP day that has already passed this month: assume this
    // month's SIP is in the invested amount, so auto-SIP doesn't add it again.
    final old = await (db.select(db.funds)..where((t) => t.id.equals(id))).getSingleOrNull();
    final month = YearMonth.of(now).toApi();
    final day = sipDay;
    final markPaid =
        old != null &&
        day != null &&
        old.sipDay != day &&
        old.lastSipMonth != month &&
        now.day >= day;
    await (db.update(
      db.funds,
    )..where((t) => t.id.equals(id))).write(markPaid ? c.copyWith(lastSipMonth: Value(month)) : c);
    return id;
  }

  /// One SIP day for every fund that has a SIP.
  Future<void> setSipDayForAll(int day) async {
    final funds = await db.select(db.funds).get();
    for (final f in funds.where((f) => f.sip > 0)) {
      await saveFund(
        id: f.id,
        name: f.name,
        invested: f.invested,
        currentValue: f.currentValue,
        sip: f.sip,
        sipDay: day,
      );
    }
  }

  Future<int> saveStock({
    int? id,
    required String name,
    required int invested,
    int? currentValue,
    int? quantity,
  }) async {
    final c = StocksCompanion(
      name: Value(name.trim()),
      invested: Value(invested),
      currentValue: Value(currentValue),
      quantity: Value(quantity),
    );
    if (id == null) return db.into(db.stocks).insert(c);
    await (db.update(db.stocks)..where((t) => t.id.equals(id))).write(c);
    return id;
  }

  Future<int> saveLoan({
    int? id,
    required String name,
    required String lender,
    required String accountNumber,
    required String type,
    required int principal,
    required int outstanding,
    required int rateBps,
    required int tenureMonths,
    required int emi,
    required DateTime startDate,
    int? emiDay,
    bool closed = false,
  }) async {
    final c = LoansCompanion(
      name: Value(name.trim()),
      lender: Value(lender.trim()),
      accountNumber: Value(accountNumber.trim()),
      type: Value(type),
      principal: Value(principal),
      outstanding: Value(outstanding),
      rateBps: Value(rateBps),
      tenureMonths: Value(tenureMonths),
      emi: Value(emi),
      startDate: Value(startDate.millisecondsSinceEpoch),
      emiDay: Value(emiDay),
      closed: Value(closed),
    );
    if (id == null) return db.into(db.loans).insert(c);
    await (db.update(db.loans)..where((t) => t.id.equals(id))).write(c);
    return id;
  }

  /// Records a loan payment. [interest] is the part that doesn't reduce the
  /// loan (0 for a prepayment). With [fromBank] the bank balance goes down too;
  /// leave it null when the bank SMS already recorded the debit.
  Future<void> payLoan(
    Loan loan, {
    required int amount,
    required int interest,
    HolderRef? fromBank,
    DateTime? at,
    bool prepayment = false,
  }) => db.transaction(() async {
    await addEntry(
      kind: EntryKind.loanEmi,
      amount: amount,
      from: fromBank,
      to: (type: Holder.loan, id: loan.id),
      category: Category.emi,
      merchant: loan.name,
      note: prepayment ? 'Prepayment' : 'EMI',
      at: at,
      interest: interest,
    );
    if (!prepayment) {
      await (db.update(db.loans)..where((t) => t.id.equals(loan.id))).write(
        LoansCompanion(lastEmiMonth: Value(YearMonth.of(at ?? now).toApi())),
      );
    }
    final after = await (db.select(db.loans)..where((t) => t.id.equals(loan.id))).getSingle();
    if (after.outstanding <= 0 && !after.closed) {
      await (db.update(
        db.loans,
      )..where((t) => t.id.equals(loan.id))).write(const LoansCompanion(closed: Value(true)));
    }
  });

  /// Deletes a holder. Its entries stay as history, detached from it.
  Future<void> deleteHolder(Holder type, int id) => db.transaction(() async {
    await db.customUpdate(
      'UPDATE entries SET from_type = NULL, from_id = NULL WHERE from_type = ? AND from_id = ?',
      variables: [Variable.withString(type.id), Variable.withInt(id)],
      updates: {db.entries},
    );
    await db.customUpdate(
      'UPDATE entries SET to_type = NULL, to_id = NULL WHERE to_type = ? AND to_id = ?',
      variables: [Variable.withString(type.id), Variable.withInt(id)],
      updates: {db.entries},
    );
    switch (type) {
      case Holder.bank:
        await (db.delete(db.banks)..where((t) => t.id.equals(id))).go();
      case Holder.card:
        await (db.delete(db.creditCards)..where((t) => t.id.equals(id))).go();
      case Holder.fund:
        await (db.delete(db.funds)..where((t) => t.id.equals(id))).go();
      case Holder.stock:
        await (db.delete(db.stocks)..where((t) => t.id.equals(id))).go();
      case Holder.loan:
        await (db.delete(db.loans)..where((t) => t.id.equals(id))).go();
    }
  });

  // ---------------------------------------------------------------- prefs

  Future<String?> pref(String key) async =>
      (await (db.select(db.prefs)..where((t) => t.key.equals(key))).getSingleOrNull())?.value;

  Future<void> setPref(String key, String value) =>
      db.into(db.prefs).insertOnConflictUpdate(PrefsCompanion.insert(key: key, value: value));

  Future<void> deletePref(String key) =>
      (db.delete(db.prefs)..where((t) => t.key.equals(key))).go();

  /// Every pref whose key starts with [prefix].
  Future<Map<String, String>> prefsWithPrefix(String prefix) async {
    final rows = await (db.select(db.prefs)..where((t) => t.key.like('$prefix%'))).get();
    return {for (final r in rows) r.key: r.value};
  }

  Stream<String?> watchPref(String key) => (db.select(
    db.prefs,
  )..where((t) => t.key.equals(key))).watchSingleOrNull().map((p) => p?.value);

  static String? _blankToNull(String? s) => s == null || s.trim().isEmpty ? null : s.trim();
}

/// The result of matching a bank or card to a statement.
class StatementCheck {
  const StatementCheck({
    required this.holder,
    required this.closing,
    required this.asOf,
    required this.added,
    required this.removed,
    required this.entries,
    required this.current,
  });

  final HolderRef holder;

  /// The statement's closing balance (bank) or total due (card).
  final int closing;
  final DateTime asOf;

  /// Recorded after [asOf]: money in (bank) / new spends (card).
  final int added;

  /// Recorded after [asOf]: money out (bank) / payments (card).
  final int removed;
  final int entries;

  /// The balance or dues the app shows now.
  final int current;

  int get newBalance => closing + added - removed;
  int get difference => newBalance - current;
}

/// When a bank or card was last set from a statement.
class StatementMark {
  const StatementMark({required this.closing, required this.asOf, required this.setAt});

  final int closing;
  final DateTime asOf;
  final DateTime setAt;

  static StatementMark? fromJson(String? raw) {
    if (raw == null) return null;
    try {
      final m = jsonDecode(raw);
      if (m is! Map) return null;
      final closing = m['closing'];
      final asOf = m['asOf'];
      final setAt = m['setAt'];
      if (closing is! int || asOf is! int || setAt is! int) return null;
      return StatementMark(
        closing: closing,
        asOf: DateTime.fromMillisecondsSinceEpoch(asOf),
        setAt: DateTime.fromMillisecondsSinceEpoch(setAt),
      );
    } on FormatException {
      return null;
    }
  }
}

/// A card statement read from SMS.
class CardStatement {
  const CardStatement({
    required this.cardId,
    required this.due,
    required this.date,
    this.min,
    this.dueDate,
  });

  final int cardId;
  final int due;
  final int? min;

  /// The statement date (its balance is the dues at the end of this day).
  final DateTime date;
  final DateTime? dueDate;

  /// End of the statement day, the moment [due] was correct.
  DateTime get asOf => DateTime(date.year, date.month, date.day, 23, 59, 59, 999);

  static CardStatement? fromJson(int cardId, String? raw) {
    if (raw == null) return null;
    try {
      final m = jsonDecode(raw);
      if (m is! Map) return null;
      final due = m['due'];
      final date = parseApiDate(m['date'] as String?);
      if (due is! int || date == null) return null;
      return CardStatement(
        cardId: cardId,
        due: due,
        min: m['min'] as int?,
        date: date,
        dueDate: parseApiDate(m['dueDate'] as String?),
      );
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }
}
