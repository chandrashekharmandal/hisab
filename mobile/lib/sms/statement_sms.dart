import 'package:flutter/foundation.dart';

import '../core/money/money.dart';
import '../core/util/dates.dart';
import 'sms_text.dart';

/// A credit card statement SMS ("Your HDFC Bank Credit Card XX1234 statement
/// is generated. Total amount due Rs 12,345.00, min due Rs 620. Due by
/// 05-Dec-26"). These aren't payments: they say what the card owed on the
/// statement date, which can be used to correct the card's dues.
@immutable
class StatementSms {
  const StatementSms({
    required this.totalDue,
    required this.statementDate,
    this.lastFour,
    this.minDue,
    this.dueDate,
  });

  /// Last digits of the card, as printed.
  final String? lastFour;
  final Money totalDue;
  final Money? minDue;

  /// `YYYY-MM-DD`: the date the statement was made (the message's own date
  /// when it doesn't say).
  final String statementDate;

  /// `YYYY-MM-DD`, when the message gives it.
  final String? dueDate;

  @override
  String toString() =>
      'StatementSms(card: $lastFour, due: ${totalDue.paise}, min: ${minDue?.paise}, '
      'date: $statementDate, dueDate: $dueDate)';
}

abstract final class StatementSmsParser {
  static RegExp _re(String p) => RegExp(p, caseSensitive: false);

  static const _num = r'(\d[\d,]*(?:\.\d{1,2})?)';
  static const _rs = r'(?:rs\.?|inr|₹)\s*:?\s*';

  static final _statement = _re(
    r'\bstatement\b|\bstmt\b|\be-?statement\b|\bbill (?:is )?generated\b',
  );
  static final _card = _re(r'\bcard\b|\bcc\b');
  static const _totalLabel =
      r'\b(?:total|tot\.?)\s*(?:amt\.?|amount)?\s*(?:due|payable|outstanding)\s*(?:is|of|:|-|=)?\s*';
  static final _total = _re('$_totalLabel$_rs$_num');
  static final _amountDue = _re(
    r'\b(?:amt\.?|amount)\s*(?:due|payable)\s*(?:is|of|:|-|=)?\s*' + _rs + _num,
  );
  static final _min = _re(
    r'\bmin(?:imum)?\.?\s*(?:amt\.?|amount)?\s*(?:due|payable)\s*(?:is|of|:|-|=)?\s*' + _rs + _num,
  );
  static final _dueDate = _re(
    r'\b(?:payment due date|due date|due by|due on|pay by|payable by|to be paid by)\s*(?:is|:|-)?\s*',
  );
  static final _statementDate = _re(
    r'\b(?:(?:statement|stmt)\s*(?:date[d]?|dt\.?)|dated|generated on|as on|as of)\s*[:\-]?\s*',
  );

  /// Null unless [body] is a card statement with a total due.
  static StatementSms? parse(String body, DateTime receivedAt) {
    final text = body.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (!_statement.hasMatch(text) || !_card.hasMatch(text)) return null;

    Money? total;
    final t = _total.firstMatch(text);
    if (t != null) total = Money.tryParse(t.group(1)!, allowGrouping: true);
    if (total == null) {
      for (final m in _amountDue.allMatches(text)) {
        final before = text.substring(m.start < 12 ? 0 : m.start - 12, m.start).toLowerCase();
        if (before.contains('min')) continue;
        total = Money.tryParse(m.group(1)!, allowGrouping: true);
        if (total != null) break;
      }
    }
    if (total == null) return null;

    final minMatch = _min.firstMatch(text);
    final min = minMatch == null ? null : Money.tryParse(minMatch.group(1)!, allowGrouping: true);

    String? dateAfter(RegExp label) {
      final m = label.firstMatch(text);
      if (m == null) return null;
      final rest = text.substring(m.end, m.end + 24 > text.length ? text.length : m.end + 24);
      final d = SmsText.transactionDate(rest, receivedAt);
      // transactionDate falls back to receivedAt when nothing parses.
      return d == formatApiDate(receivedAt) && !_hasDate(rest) ? null : d;
    }

    return StatementSms(
      lastFour: SmsText.cardDigits(text) ?? SmsText.lastFour(text),
      totalDue: total,
      minDue: min,
      statementDate: dateAfter(_statementDate) ?? formatApiDate(receivedAt),
      dueDate: dateAfter(_dueDate),
    );
  }

  static bool _hasDate(String s) =>
      RegExp(r'\d{1,2}[-/.\s]?(?:\d{1,2}|[a-z]{3})', caseSensitive: false).hasMatch(s);
}
