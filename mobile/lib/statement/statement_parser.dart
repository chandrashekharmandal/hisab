import 'package:flutter/foundation.dart' show immutable;

import '../sms/sms_text.dart';

/// A bank account or credit card statement, read from the text of its PDF.
///
/// Banks lay statements out differently, so this works from the shape of a
/// transaction row rather than one bank's format: a row starts with a date
/// and ends with money amounts. For bank accounts the running balance on
/// each row tells money in from money out; for cards a `Cr` mark does.
@immutable
class ParsedStatement {
  const ParsedStatement({
    required this.isCard,
    required this.rows,
    this.lastFour,
    this.periodFrom,
    this.periodTo,
    this.opening,
    this.closing,
    this.totalDue,
    this.minDue,
  });

  final bool isCard;

  /// Last digits of the account or card number printed on it.
  final String? lastFour;
  final DateTime? periodFrom;
  final DateTime? periodTo;

  /// Bank: balances at the start and end of the period (paise).
  final int? opening;
  final int? closing;

  /// Card: what the statement says is owed (paise).
  final int? totalDue;
  final int? minDue;

  final List<StatementRow> rows;

  /// The day the statement's balance (or total due) was correct.
  DateTime? get endDate {
    if (periodTo != null) return periodTo;
    if (rows.isEmpty) return null;
    return rows.map((r) => r.date).reduce((a, b) => a.isAfter(b) ? a : b);
  }

  /// The closing figure the account should be set from.
  int? get closingFigure => isCard ? totalDue : (closing ?? rows.lastOrNull?.balance);

  int get moneyIn => rows.where((r) => r.credit).fold(0, (a, r) => a + r.amount);
  int get moneyOut => rows.where((r) => !r.credit).fold(0, (a, r) => a + r.amount);
}

@immutable
class StatementRow {
  const StatementRow({
    required this.date,
    required this.description,
    required this.amount,
    required this.credit,
    this.balance,
    this.sureOfDirection = true,
  });

  final DateTime date;
  final String description;

  /// Always positive, paise.
  final int amount;

  /// Money in (bank) or a payment/refund (card).
  final bool credit;

  /// Running balance after this row, when the statement prints one.
  final int? balance;

  /// False when neither a balance nor a Cr/Dr mark decided the direction.
  final bool sureOfDirection;

  StatementRow withDirection(bool credit) => StatementRow(
    date: date,
    description: description,
    amount: amount,
    credit: credit,
    balance: balance,
  );

  @override
  String toString() =>
      'Row(${date.toIso8601String().substring(0, 10)}, ${credit ? '+' : '-'}$amount, '
      'bal $balance, "$description")';
}

abstract final class StatementParser {
  static RegExp _re(String p) => RegExp(p, caseSensitive: false);

  static const _months = [
    'jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec', //
  ];

  /// A date at the very start of a line: 01/11/2026, 01-11-26, 01.11.2026,
  /// 2026-11-01, 01 Nov 2026, 01-Nov-26, 01Nov2026, Nov 01, 2026.
  static final _leadingDate = _re(
    r'^\s*(?:'
    r'(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{2,4})|'
    r'(\d{4})-(\d{2})-(\d{2})|'
    r'(\d{1,2})[\s\-]?(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*[\s\-,]*(\d{2,4})|'
    r'(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\s+(\d{1,2}),?\s+(\d{4})'
    r')\b',
  );

  static final _trailingDate = RegExp(r'\s+\d{1,2}[/\-.]\d{1,2}[/\-.]\d{2,4}$');

  /// A money amount with paise, optionally signed or marked Cr/Dr.
  static final _amount = _re(
    r'(?<![\d.])([-+]?)(?:rs\.?|inr|₹)?\s?(\d{1,3}(?:,\d{2,3})*(?:\.\d{2})|\d+\.\d{2}|(?<=\s)\.\d{2})'
    r'(?:\s?(cr|dr|c|d)\b\.?)?(?![\d])',
  );

  static final _cardWords = _re(
    r'credit card|card statement|total (?:amount )?due|minimum (?:amount )?due|total dues|'
    r'card number|card no',
  );

  /// Lines that look like rows but aren't transactions.
  static final _notARow = _re(
    r'opening balance|closing balance|balance (?:b/?f|c/?f|brought|carried)|'
    r'brought forward|carried forward|^\s*total\b|transaction total|end of statement|statement (?:date|period)|'
    r'payment due date|due date|page \d+|generated on',
  );

  static final _header = _re(
    r'^\s*(?:date|txn date|transaction date|value date|particulars|narration|description|'
    r'details|withdrawals?|deposits?|debit|credit|balance|chq|ref)\b',
  );

  /// A card statement row that pays the card or refunds it, when there's no Cr mark.
  static final _cardCreditWords = _re(
    r'payment received|thank you|payment.*(?:recd|rcvd|received)|refund|reversal|cashback|'
    r'\bbbps\b|neft.*payment|autopay',
  );

  static final _bankCreditWords = _re(
    r'\bcr\b|credit|credited|deposit|salary|\bsal\b|refund|reversal|interest|int\.?\s?pd|'
    r'received|\bby\b|neft.*cr|imps.*cr|upi/cr|/cr/',
  );

  static int? _paise(String s) {
    final t = s.replaceAll(',', '');
    final v = double.tryParse(t);
    return v == null ? null : (v * 100).round();
  }

  static DateTime? _dateFrom(RegExpMatch m) {
    int year(String y) {
      final v = int.parse(y);
      return v < 100 ? 2000 + v : v;
    }

    DateTime? make(int y, int mo, int d) {
      if (mo < 1 || mo > 12 || d < 1 || d > 31) return null;
      final dt = DateTime(y, mo, d);
      return dt.month == mo ? dt : null;
    }

    if (m.group(1) != null) {
      return make(year(m.group(3)!), int.parse(m.group(2)!), int.parse(m.group(1)!));
    }
    if (m.group(4) != null) {
      return make(int.parse(m.group(4)!), int.parse(m.group(5)!), int.parse(m.group(6)!));
    }
    if (m.group(7) != null) {
      return make(
        year(m.group(9)!),
        _months.indexOf(m.group(8)!.toLowerCase()) + 1,
        int.parse(m.group(7)!),
      );
    }
    if (m.group(10) != null) {
      return make(
        int.parse(m.group(12)!),
        _months.indexOf(m.group(10)!.toLowerCase()) + 1,
        int.parse(m.group(11)!),
      );
    }
    return null;
  }

  /// Any date anywhere in [s] (for headers such as "Period: 01/11/26 to 30/11/26").
  static List<DateTime> _datesIn(String s) {
    final out = <DateTime>[];
    final any = _re(
      r'(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{2,4})|(\d{4})-(\d{2})-(\d{2})|'
      r'(\d{1,2})[\s\-]?(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*[\s\-,]*(\d{2,4})|'
      r'(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\s+(\d{1,2}),?\s+(\d{4})',
    );
    for (final m in any.allMatches(s)) {
      final d = _dateFrom(m);
      if (d != null) out.add(d);
    }
    return out;
  }

  /// The amount printed after [label] on the same line (never a date).
  static int? _labelled(String text, String label) {
    final re = _re(
      '$label[^0-9\\n]{0,30}?(?:rs\\.?|inr|₹)?[ \\t]?'
      '(\\d{1,3}(?:,\\d{2,3})+(?:\\.\\d{1,2})?|\\d+\\.\\d{1,2}|\\d+)(?![/\\-.]?\\d)'
      '(?:[ \\t]?(cr|dr))?',
    );
    for (final m in re.allMatches(text)) {
      final v = _paise(m.group(1)!);
      if (v == null) continue;
      // A balance marked Dr is overdrawn.
      return m.group(2)?.toLowerCase() == 'dr' && label.contains('balance') ? -v : v;
    }
    return null;
  }

  static final _headerWord = _re(
    r'\b(?:date|narration|particulars|description|details|withdrawals?|deposits?|debit|'
    r'credit|balance|chq|cheque|ref|value)\b',
  );

  /// A column-title line ("Date Narration Chq./Ref.No. … Balance"): two or
  /// more column words. A narration line such as "Ref#Z785…" has one.
  static bool _isTableHeader(String line) =>
      _headerWord.allMatches(line).map((m) => m.group(0)!.toLowerCase()).toSet().length >= 2;

  /// Some banks print each cell on its own line: the date alone, the
  /// narration over a few lines, then the amounts. Joins those back into one
  /// line per row; one-line rows pass through unchanged.
  static List<String> _joinSplitRows(List<String> lines) {
    final out = <String>[];
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final dm = _leadingDate.firstMatch(line);
      if (dm != null && !_notARow.hasMatch(line) && !_amount.hasMatch(line.substring(dm.end))) {
        final parts = [line];
        var j = i + 1;
        var done = false;
        while (j < lines.length && parts.length < 9) {
          final next = lines[j];
          if (_leadingDate.hasMatch(next) || _notARow.hasMatch(next) || _isTableHeader(next)) {
            break;
          }
          parts.add(next);
          j++;
          if (_amount.hasMatch(next)) {
            done = true;
            break;
          }
        }
        if (done) {
          out.add(parts.join(' '));
          i = j - 1;
          continue;
        }
      }
      out.add(line);
    }
    return out;
  }

  static ParsedStatement parse(List<String> lines) {
    final clean = [
      for (final l in lines)
        if (l.trim().isNotEmpty) l.replaceAll(RegExp(r'[ \t]+'), ' ').trim(),
    ];
    final text = clean.join('\n');
    final isCard =
        _re(r'minimum (?:amount )?due').hasMatch(text) ||
        (_cardWords.hasMatch(text) &&
            !_re(r'savings|current account|opening balance').hasMatch(text));

    // ---- header facts ---------------------------------------------------
    String? lastFour;
    final acct = _re(
      r'(?:a/?c|account|card)\s*(?:no\.?|number|num)?\s*[:\-]?\s*'
      r'((?:[x*\d]{2,6}[\s\-]?){1,5}\d{3,4})\b',
    ).firstMatch(text);
    if (acct != null) {
      final digits = acct.group(1)!.replaceAll(RegExp(r'[^0-9]'), '');
      if (digits.length >= 3) {
        lastFour = digits.substring(digits.length - (digits.length < 4 ? digits.length : 4));
      }
    }
    lastFour ??= SmsText.lastFour(text);

    DateTime? from;
    DateTime? to;
    // "Period: 01/11/26 to 30/11/26", "for the period (From: 07-06-2026 To: 07-12-2026)".
    // Take both dates from the line naming the period (or it and the next).
    final periodWord = _re(r'statement period|\bperiod\b|\bfrom\b');
    for (var i = 0; i < clean.length && from == null; i++) {
      if (!periodWord.hasMatch(clean[i]) || _leadingDate.hasMatch(clean[i])) continue;
      var d = _datesIn(clean[i]);
      if (d.length < 2 && i + 1 < clean.length) d = _datesIn('${clean[i]} ${clean[i + 1]}');
      if (d.length >= 2 && !d[1].isBefore(d[0])) {
        from = d[0];
        to = d[1];
      }
    }
    if (to == null && isCard) {
      final sd = _re(r'statement date\s*[:\-]?\s*(.{6,20})').firstMatch(text);
      if (sd != null) {
        final d = _datesIn(sd.group(1)!);
        if (d.isNotEmpty) to = d.first;
      }
    }

    final opening = _labelled(text, r'opening balance');
    final closing = _labelled(text, r'closing balance');
    final totalDue = isCard
        ? (_labelled(text, r'total (?:amount )?due') ??
              _labelled(text, r'total dues') ??
              _labelled(text, r'total outstanding'))
        : null;
    final minDue = isCard ? _labelled(text, r'minimum (?:amount )?due') : null;

    // ---- rows -----------------------------------------------------------
    final raw =
        <({DateTime date, String desc, List<({int v, String sign, String? mark})> amounts})>[];
    var canWrap = false;
    for (final line in _joinSplitRows(clean)) {
      final dm = _leadingDate.firstMatch(line);
      if (dm == null) {
        if (_notARow.hasMatch(line) || _header.hasMatch(line)) canWrap = false;
        // A narration that wrapped onto the next line.
        if (canWrap &&
            raw.isNotEmpty &&
            !_header.hasMatch(line) &&
            !_notARow.hasMatch(line) &&
            _amount.allMatches(line).isEmpty &&
            line.length < 80) {
          final last = raw.removeLast();
          final desc = last.desc.split(' ').length > 18 ? last.desc : '${last.desc} $line';
          raw.add((date: last.date, desc: desc, amounts: last.amounts));
        }
        continue;
      }
      final date = _dateFrom(dm);
      if (date == null || _notARow.hasMatch(line)) continue;
      var rest = line.substring(dm.end).trim();
      // A value date right after the transaction date.
      final vd = _leadingDate.firstMatch(rest);
      if (vd != null) rest = rest.substring(vd.end).trim();
      final amounts = [
        for (final m in _amount.allMatches(rest))
          (v: _paise(m.group(2)!) ?? 0, sign: m.group(1) ?? '', mark: m.group(3)?.toLowerCase()),
      ];
      if (amounts.isEmpty) continue;
      // The description is what's left before the first amount.
      final firstAmt = _amount.firstMatch(rest)!;
      var desc = rest.substring(0, firstAmt.start).trim();
      // A value date printed after the narration and reference (HDFC style).
      desc = desc.replaceFirst(_trailingDate, '').replaceAll(RegExp(r'\s{2,}'), ' ');
      raw.add((date: date, desc: desc, amounts: amounts));
      canWrap = true;
    }

    final rows = <StatementRow>[];
    int? prevBalance = isCard ? null : opening;
    for (final r in raw) {
      final a = r.amounts;
      int amount;
      int? balance;
      bool? credit;
      if (isCard) {
        final x = a.last;
        amount = x.v;
        if (x.mark == 'cr' || x.mark == 'c' || x.sign == '-' || x.sign == '+') {
          credit = true;
        } else if (x.mark == 'dr' || x.mark == 'd') {
          credit = false;
        }
        credit ??= _cardCreditWords.hasMatch(r.desc);
        rows.add(StatementRow(date: r.date, description: r.desc, amount: amount, credit: credit));
        continue;
      }
      // Bank rows: [withdrawal] [deposit] balance, with empty columns left out.
      if (a.length >= 3) {
        final w = a[a.length - 3].v;
        final dep = a[a.length - 2].v;
        balance = a.last.mark == 'dr' ? -a.last.v : a.last.v;
        if (w > 0 && dep == 0) {
          amount = w;
          credit = false;
        } else if (dep > 0 && w == 0) {
          amount = dep;
          credit = true;
        } else {
          amount = dep > 0 ? dep : w;
        }
      } else if (a.length == 2) {
        amount = a.first.v;
        balance = a.last.mark == 'dr' ? -a.last.v : a.last.v;
        if (a.first.mark == 'cr') credit = true;
        if (a.first.mark == 'dr') credit = false;
      } else {
        amount = a.first.v;
        if (a.first.mark == 'cr') credit = true;
        if (a.first.mark == 'dr') credit = false;
      }
      if (amount <= 0) continue;
      var sure = credit != null;
      // The running balance settles it.
      if (prevBalance != null && balance != null) {
        final delta = balance - prevBalance;
        if (delta == amount) {
          credit = true;
          sure = true;
        } else if (delta == -amount) {
          credit = false;
          sure = true;
        }
      }
      if (credit == null) {
        credit = _bankCreditWords.hasMatch(r.desc);
        sure = false;
      }
      rows.add(
        StatementRow(
          date: r.date,
          description: r.desc,
          amount: amount,
          credit: credit,
          balance: balance,
          sureOfDirection: sure,
        ),
      );
      if (balance != null) prevBalance = balance;
    }

    return ParsedStatement(
      isCard: isCard,
      rows: rows,
      lastFour: lastFour,
      periodFrom:
          from ??
          (rows.isEmpty ? null : rows.map((r) => r.date).reduce((a, b) => a.isBefore(b) ? a : b)),
      periodTo: to,
      opening: opening,
      closing: closing,
      totalDue: totalDue,
      minDue: minDue,
    );
  }
}
