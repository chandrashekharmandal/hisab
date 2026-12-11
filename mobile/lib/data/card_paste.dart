import 'database.dart';

/// One card's details found in pasted text.
class PastedCard {
  const PastedCard({required this.number, this.expiry, this.cvv, this.card});

  final String number;

  /// `MM/YY`.
  final String? expiry;
  final String? cvv;

  /// The saved card it belongs to (by last 4 digits), if any.
  final CreditCard? card;

  String get last4 => number.substring(number.length - 4);
}

final _number = RegExp(r'(?<!\d)(\d{4}[ -]?\d{4,6}[ -]?\d{4,5}(?:[ -]?\d{1,4})?)(?!\d)');
final _expiry = RegExp(r'(?<!\d)(0[1-9]|1[0-2])\s*/\s*(\d{4}|\d{2})(?!\d)');
final _cvv = RegExp(r'(?<![\d/.,])(\d{3,4})(?![\d/.,])');

/// Finds card numbers (15–16 digits), each with the expiry
/// (MM/YY) and CVV (3–4 digits after the expiry) on the same line, e.g. a
/// row copied from a notes app or spreadsheet:
/// `HDFC  "5555 5555 5555 4444"  50000  1234  12/30  123`.
List<PastedCard> parseCardText(String text, List<CreditCard> cards) {
  final out = <PastedCard>[];
  final seen = <String>{};
  for (final line in text.split(RegExp(r'[\r\n]+'))) {
    for (final m in _number.allMatches(line)) {
      final digits = m.group(1)!.replaceAll(RegExp(r'\D'), '');
      if (digits.length < 15 || digits.length > 16 || !seen.add(digits)) continue;
      final last4 = digits.substring(digits.length - 4);
      final match = cards.where((c) => c.last4 == last4).firstOrNull;
      // Unknown numbers must at least look like a card (Luhn); a number that
      // ends like one of your cards is kept even with a typo elsewhere.
      if (match == null && !_luhn(digits)) continue;
      final rest = line.substring(m.end);
      final e = _expiry.firstMatch(rest);
      String? expiry;
      String? cvv;
      if (e != null) {
        final y = e.group(2)!;
        expiry = '${e.group(1)}/${y.length == 4 ? y.substring(2) : y}';
        final c = _cvv.firstMatch(rest.substring(e.end));
        cvv = c?.group(1);
      }
      out.add(PastedCard(number: digits, expiry: expiry, cvv: cvv, card: match));
    }
  }
  return out;
}

bool _luhn(String digits) {
  var sum = 0;
  var alt = false;
  for (var i = digits.length - 1; i >= 0; i--) {
    var d = digits.codeUnitAt(i) - 48;
    if (alt) {
      d *= 2;
      if (d > 9) d -= 9;
    }
    sum += d;
    alt = !alt;
  }
  return sum % 10 == 0;
}
