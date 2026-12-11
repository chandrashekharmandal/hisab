import 'package:drift/drift.dart';

import '../data/apps.dart';
import '../data/categories.dart';
import '../data/database.dart';
import '../data/ledger.dart';
import '../sms/sms_text.dart';
import '../sms/tx_enums.dart';
import 'statement_parser.dart';

/// What importing a statement into one account would do.
class ImportPlan {
  ImportPlan({
    required this.holder,
    required this.statement,
    required this.asOf,
    required this.closing,
    required this.matched,
    required this.missing,
    required this.extra,
  });

  final HolderRef holder;
  final ParsedStatement statement;

  /// End of the statement's last day.
  final DateTime asOf;

  /// Closing balance (bank) or total due (card) to set.
  final int? closing;

  /// Statement rows already in the app.
  final List<(StatementRow, Entry)> matched;

  /// Statement rows the app doesn't have yet (they'll be added).
  final List<StatementRow> missing;

  /// Entries in the app for this account and period that the statement
  /// doesn't list (duplicates, or recorded against the wrong account).
  final List<Entry> extra;
}

class ImportResult {
  const ImportResult({required this.added, required this.removed, this.check});

  final int added;
  final int removed;
  final StatementCheck? check;
}

/// Matches a parsed statement against your records and brings the account
/// in line with it.
class StatementImporter {
  StatementImporter(this.ledger);

  final Ledger ledger;

  static DateTime _endOf(DateTime d) => DateTime(d.year, d.month, d.day, 23, 59, 59, 999);

  /// The bank or card the statement belongs to, by the digits it prints.
  Future<HolderRef?> guessHolder(ParsedStatement s) async {
    final l4 = s.lastFour;
    if (l4 == null) return null;
    if (s.isCard) {
      final hits = (await ledger.cards()).where((c) => c.last4.isNotEmpty && c.last4.endsWith(l4));
      if (hits.length == 1) return (type: Holder.card, id: hits.first.id);
    } else {
      final hits = (await ledger.banks()).where(
        (b) => b.accountNumber.replaceAll(RegExp(r'\D'), '').endsWith(l4),
      );
      if (hits.length == 1) return (type: Holder.bank, id: hits.first.id);
    }
    return null;
  }

  /// Is [e] money into [h] (true), out of it (false), or not about it (null)?
  static bool? _intoHolder(Entry e, HolderRef h) {
    if (e.toType == h.type.id && e.toId == h.id) return true;
    if (e.fromType == h.type.id && e.fromId == h.id) return false;
    return null;
  }

  Future<ImportPlan> plan(ParsedStatement s, HolderRef h) async {
    final end = s.endDate ?? ledger.now;
    final asOf = _endOf(end);
    final start = s.periodFrom ?? (s.rows.isEmpty ? end : s.rows.first.date);
    const slack = Duration(days: 4);
    final all =
        await (ledger.db.select(ledger.db.entries)..where(
              (e) => e.at.isBetweenValues(
                start.subtract(slack).millisecondsSinceEpoch,
                asOf.add(slack).millisecondsSinceEpoch,
              ),
            ))
            .get();
    final mine = [
      for (final e in all)
        if (_intoHolder(e, h) != null) e,
    ];

    final used = <int>{};
    final matched = <(StatementRow, Entry)>[];
    final missing = <StatementRow>[];
    for (final r in s.rows) {
      // Money into a bank = credit; into a card = a payment or refund = credit.
      final wantInto = r.credit;
      final refs = RegExp(r'\d{10,}').allMatches(r.description).map((m) => m.group(0)!).toSet();
      Entry? best;
      var bestGap = 1 << 62;
      for (final e in mine) {
        if (used.contains(e.id) || e.amount != r.amount) continue;
        if (_intoHolder(e, h) != wantInto) continue;
        final gap = (e.at - r.date.add(const Duration(hours: 12)).millisecondsSinceEpoch).abs();
        final sameRef = e.ref != null && refs.contains(e.ref);
        if (!sameRef && gap > slack.inMilliseconds) continue;
        final score = sameRef ? -1 : gap;
        if (score < bestGap) {
          bestGap = score;
          best = e;
        }
      }
      if (best != null) {
        used.add(best.id);
        matched.add((r, best));
      } else {
        missing.add(r);
      }
    }
    final extra = [
      for (final e in mine)
        if (!used.contains(e.id) &&
            !e.needsReview &&
            e.at >= DateTime(start.year, start.month, start.day).millisecondsSinceEpoch &&
            e.at <= asOf.millisecondsSinceEpoch)
          e,
    ];
    return ImportPlan(
      holder: h,
      statement: s,
      asOf: asOf,
      closing: s.closingFigure,
      matched: matched,
      missing: missing,
      extra: extra,
    );
  }

  static final _cardPayment = RegExp(
    r'credit\s*card|\bcc\b.*(?:payment|pymt)|card\s*(?:payment|bill)|cred\s*club|'
    r'billdesk.*card|autopay.*card|bill\s*pay.*(?:cc|card)|\bcc\s*pay|ccpay',
    caseSensitive: false,
  );
  static final _atm = RegExp(
    r'\batm\b|\batw\b|cash\s*(?:wdl|withdrawal)|\bnwd\b',
    caseSensitive: false,
  );
  static final _invest = RegExp(
    r'\bsip\b|mutual\s*fund|\bmf\b|zerodha|groww|\bnps\b|\bppf\b|indian clearing corp|bse ltd|nse clearing',
    caseSensitive: false,
  );
  static final _refund = RegExp(r'refund|reversal|reversed|cashback', caseSensitive: false);
  static final _cardCredit = RegExp(
    r'payment|thank you|bbps|neft|imps|upi|autopay',
    caseSensitive: false,
  );

  /// A short payee name from a statement narration.
  static String merchantOf(StatementRow r) {
    final m = SmsText.merchant(r.description, r.credit ? TxDirection.credit : TxDirection.debit);
    if (m != null && m.length > 2) return m;
    var d = r.description
        .replaceAll(RegExp(r'\b\d{6,}\b'), ' ')
        .replaceAll(RegExp(r'[/\-_*]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    d = d.replaceFirst(
      RegExp(
        r'^(?:upi|neft|imps|rtgs|pos|ecom|to transfer|by transfer|trf|ach|nach)\b\s*',
        caseSensitive: false,
      ),
      '',
    );
    if (d.isEmpty) d = r.description.trim();
    return d.length > 40 ? d.substring(0, 40).trim() : d;
  }

  /// Adds the missing rows (except [skip]), deletes [remove], then sets the
  /// account from the statement's closing figure.
  Future<ImportResult> apply(
    ImportPlan p, {
    Set<StatementRow> skip = const {},
    Set<int> remove = const {},
  }) => ledger.db.transaction(() async {
    var removed = 0;
    for (final e in p.extra) {
      if (!remove.contains(e.id)) continue;
      await ledger.deleteEntry(e);
      removed++;
    }
    final rules = await ledger.categoryRules();
    final appRules = await ledger.appRules();
    var added = 0;
    final h = p.holder;
    final card = h.type == Holder.card;
    for (final r in p.missing) {
      if (skip.contains(r)) continue;
      final merchant = merchantOf(r);
      final text = '${r.description} $merchant';
      final app = r.credit
          ? null
          : classifyApp(merchant: merchant, text: r.description, rules: appRules);
      EntryKind kind;
      Category category;
      HolderRef? from;
      HolderRef? to;
      if (!r.credit) {
        from = h;
        if (!card && _cardPayment.hasMatch(text)) {
          kind = EntryKind.cardBill;
          category = Category.cardBill;
        } else if (!card && _invest.hasMatch(text)) {
          kind = EntryKind.invest;
          category = Category.investment;
        } else {
          kind = EntryKind.spend;
          category = !card && _atm.hasMatch(text)
              ? Category.cash
              : (app?.category ?? guessCategory(merchant));
        }
      } else {
        to = h;
        if (card && !_refund.hasMatch(text) && _cardCredit.hasMatch(text)) {
          kind = EntryKind.cardBill;
          category = Category.cardBill;
        } else {
          kind = EntryKind.income;
          category = _refund.hasMatch(text)
              ? Category.refund
              : guessCategory(merchant, credit: true);
        }
      }
      if (kind == EntryKind.spend || kind == EntryKind.income) {
        final ruled = rules[merchantKey(merchant)];
        if (ruled != null) category = Category.fromId(ruled);
      }
      await ledger.addEntry(
        kind: kind,
        amount: r.amount,
        from: from,
        to: to,
        category: category,
        merchant: merchant,
        note: r.description.length > 120 ? r.description.substring(0, 120) : r.description,
        at: DateTime(r.date.year, r.date.month, r.date.day, 12),
        source: 'statement',
        // Inside the statement period: its closing balance already counts them.
        applied: false,
        app: app?.id,
      );
      added++;
    }
    StatementCheck? check;
    final closing = p.closing;
    if (closing != null) {
      check = await ledger.applyStatement(h, closing: closing, asOf: p.asOf);
    }
    return ImportResult(added: added, removed: removed, check: check);
  });
}
