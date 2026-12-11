import 'package:flutter/foundation.dart';

/// An amount of Indian rupees stored as whole paise.
///
/// The API sends money as decimal strings ("450.00"). They are parsed
/// digit-by-digit into an [int]; a `double` is never used for arithmetic.
/// The only floating-point conversion is [toChartValue], for drawing charts.
@immutable
class Money implements Comparable<Money> {
  const Money(this.paise);

  /// Whole rupees, e.g. `Money.rupees(450)` == ₹450.00.
  const Money.rupees(int rupees) : paise = rupees * 100;

  static const Money zero = Money(0);

  /// Largest value the backend stores: NUMERIC(14,2).
  static const int maxPaise = 99999999999999;

  final int paise;

  /// Parses a decimal string with up to two fractional digits.
  ///
  /// Accepts an optional sign, and — when [allowGrouping] is true — commas
  /// and a leading `₹`, `Rs`, `Rs.` or `INR` (as typed by people or found in
  /// SMS). Throws [FormatException] otherwise.
  static Money parse(String input, {bool allowGrouping = false}) {
    var s = input.trim();
    if (allowGrouping) {
      s = s.replaceFirst(RegExp(r'^(?:₹|rs\.?|inr)\s*', caseSensitive: false), '');
      s = s.replaceAll(',', '').replaceAll(' ', '');
    }
    final match = _pattern.firstMatch(s);
    if (match == null) {
      throw FormatException('Not a money amount', input);
    }
    final negative = match.group(1) == '-';
    final whole = match.group(2) ?? '';
    final fraction = match.group(3) ?? '';
    if (whole.isEmpty && fraction.isEmpty) {
      throw FormatException('Not a money amount', input);
    }
    final trimmedWhole = whole.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    if (trimmedWhole.length > 12) {
      throw FormatException('Amount too large', input);
    }
    final rupees = trimmedWhole.isEmpty ? 0 : int.parse(trimmedWhole);
    final paisePart = int.parse(fraction.padRight(2, '0'));
    final total = rupees * 100 + paisePart;
    return Money(negative ? -total : total);
  }

  static Money? tryParse(String? input, {bool allowGrouping = false}) {
    if (input == null) return null;
    try {
      return parse(input, allowGrouping: allowGrouping);
    } on FormatException {
      return null;
    }
  }

  /// Reads a JSON money value. The contract sends strings; an integer is also
  /// accepted. A JSON number with a fraction is converted through its decimal
  /// string, never through arithmetic.
  static Money? fromJson(Object? value) {
    if (value == null) return null;
    if (value is String) return parse(value);
    if (value is int) return Money.rupees(value);
    if (value is num) return parse(value.toString());
    throw FormatException('Unexpected money value', value.toString());
  }

  static final RegExp _pattern = RegExp(r'^([+-]?)(\d*)(?:\.(\d{1,2}))?$');

  bool get isNegative => paise < 0;
  bool get isZero => paise == 0;
  bool get isPositive => paise > 0;

  Money get abs => Money(paise.abs());

  Money operator +(Money other) => Money(paise + other.paise);
  Money operator -(Money other) => Money(paise - other.paise);
  Money operator -() => Money(-paise);
  bool operator <(Money other) => paise < other.paise;
  bool operator >(Money other) => paise > other.paise;
  bool operator <=(Money other) => paise <= other.paise;
  bool operator >=(Money other) => paise >= other.paise;

  /// Wire format: `"-1234.50"`.
  String toApi() {
    final a = paise.abs();
    final sign = paise < 0 ? '-' : '';
    return '$sign${a ~/ 100}.${(a % 100).toString().padLeft(2, '0')}';
  }

  String toJson() => toApi();

  /// Indian-grouped display string: `₹1,20,000.50`, `-₹450.00`.
  String format({bool symbol = true, bool showPlus = false}) {
    final a = paise.abs();
    final grouped = groupIndian(a ~/ 100);
    final fraction = (a % 100).toString().padLeft(2, '0');
    final sign = paise < 0 ? '-' : (showPlus && paise > 0 ? '+' : '');
    return '$sign${symbol ? '₹' : ''}$grouped.$fraction';
  }

  /// Text for an editable field: no symbol, no grouping, no trailing `.00`.
  String toInputText() {
    final a = paise.abs();
    final sign = paise < 0 ? '-' : '';
    final p = a % 100;
    if (p == 0) return '$sign${a ~/ 100}';
    return '$sign${a ~/ 100}.${p.toString().padLeft(2, '0')}';
  }

  /// Short label for chart axes: ₹950, ₹12.5K, ₹1.2L, ₹3.4Cr.
  String formatCompact() {
    final a = paise.abs();
    final rupees = a ~/ 100;
    final sign = paise < 0 ? '-' : '';
    String scaled(int unit, String suffix) {
      final tenths = (rupees * 10) ~/ unit;
      final whole = tenths ~/ 10;
      final dec = tenths % 10;
      return dec == 0 ? '$sign₹$whole$suffix' : '$sign₹$whole.$dec$suffix';
    }

    if (rupees >= 10000000) return scaled(10000000, 'Cr');
    if (rupees >= 100000) return scaled(100000, 'L');
    if (rupees >= 1000) return scaled(1000, 'K');
    return '$sign₹$rupees';
  }

  /// For chart rendering only. Never feed the result back into arithmetic.
  double toChartValue() => paise / 100;

  /// Groups an integer the Indian way: 1,20,00,000.
  static String groupIndian(int value) {
    final s = value.abs().toString();
    if (s.length <= 3) return value < 0 ? '-$s' : s;
    final last3 = s.substring(s.length - 3);
    var rest = s.substring(0, s.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    final out = '${parts.join(',')},$last3';
    return value < 0 ? '-$out' : out;
  }

  static Money sum(Iterable<Money> values) => values.fold(Money.zero, (a, b) => a + b);

  @override
  int compareTo(Money other) => paise.compareTo(other.paise);

  @override
  bool operator ==(Object other) => other is Money && other.paise == paise;

  @override
  int get hashCode => paise.hashCode;

  @override
  String toString() => 'Money(${toApi()})';
}

/// A two-decimal percentage from the API ("9.63"), stored as hundredths.
@immutable
class Percent {
  const Percent(this.hundredths);

  final int hundredths;

  static Percent? fromJson(Object? value) {
    if (value == null) return null;
    final m = Money.fromJson(value);
    return m == null ? null : Percent(m.paise);
  }

  /// 0.0963 for "9.63". Rendering only (progress bars, chart sizes).
  double get fraction => hundredths / 10000;

  String format() => '${Money(hundredths).toApi()}%';

  @override
  bool operator ==(Object other) => other is Percent && other.hundredths == hundredths;

  @override
  int get hashCode => hundredths.hashCode;
}
