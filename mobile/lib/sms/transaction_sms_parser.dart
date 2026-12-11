import '../core/money/money.dart';
import 'parsed_sms.dart';
import 'sms_senders.dart';
import 'sms_text.dart';
import 'tx_enums.dart';

/// Parses transaction SMS from one sender family.
abstract interface class TransactionSmsParser {
  String get id;

  bool supports(String sender);

  /// Null when the SMS is not a completed transaction (OTP, promotion,
  /// balance enquiry, failed/declined, collect request, future debit…).
  ParsedSms? parse(String sender, String body, DateTime receivedAt);
}

/// A known message layout. Named groups (`amount`, `last4`, `merchant`,
/// `ref`, `date`) override the generic heuristics when present.
class SmsPattern {
  SmsPattern(String pattern, {required this.direction, this.method})
    : regex = RegExp(pattern, caseSensitive: false);

  final RegExp regex;
  final TxDirection direction;
  final PaymentMethod? method;
}

/// Shared pipeline: ignore rules → bank layouts → heuristics.
class BankSmsParser implements TransactionSmsParser {
  BankSmsParser({
    required this.id,
    required this.institution,
    required this.senderCodes,
    this.patterns = const [],
  });

  @override
  final String id;
  final String? institution;
  final Set<String> senderCodes;
  final List<SmsPattern> patterns;

  @override
  bool supports(String sender) => senderCodes.contains(SmsSenders.normalize(sender));

  /// Institution for this message (generic parser overrides).
  String? institutionFor(String sender, String text) => institution;

  @override
  ParsedSms? parse(String sender, String body, DateTime receivedAt) {
    final text = body.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (text.isEmpty || SmsText.ignoreReason(text) != null) return null;

    RegExpMatch? match;
    SmsPattern? layout;
    for (final p in patterns) {
      match = p.regex.firstMatch(text);
      if (match != null) {
        layout = p;
        break;
      }
    }
    String? group(String name) {
      final m = match;
      if (m == null || !m.groupNames.contains(name)) return null;
      final v = m.namedGroup(name)?.trim();
      return v == null || v.isEmpty ? null : v;
    }

    final direction = layout?.direction ?? SmsText.direction(text);
    if (direction == null) return null;

    final amount =
        Money.tryParse(group('amount') ?? '', allowGrouping: true) ?? SmsText.amount(text);
    if (amount == null || !amount.isPositive) return null;

    final type = SmsText.typeHint(text, direction);
    final method = layout?.method ?? SmsText.paymentMethod(text, type);

    String? lastFour = group('last4');
    String? counterparty;
    if (type == TxType.cardPayment) {
      final card = SmsText.cardDigits(text);
      if (direction == TxDirection.debit) {
        counterparty = card;
        lastFour ??= SmsText.lastFour(text, exclude: {?card});
      } else {
        lastFour ??= card ?? SmsText.lastFour(text);
      }
    } else {
      lastFour ??= SmsText.lastFour(text);
    }
    if (lastFour != null && lastFour.length > 4) {
      lastFour = lastFour.substring(lastFour.length - 4);
    }

    final dateText = group('date');
    return ParsedSms(
      parserId: id,
      amount: amount,
      direction: direction,
      transactionType: type,
      paymentMethod: method,
      lastFour: lastFour,
      institution: institutionFor(sender, text),
      merchant: SmsText.cleanMerchant(group('merchant')) ?? SmsText.merchant(text, direction),
      referenceNumber: group('ref') ?? SmsText.reference(text),
      transactionDate: SmsText.transactionDate(dateText ?? text, receivedAt),
      counterpartyLastFour: counterparty,
      availableBalance: SmsText.availableBalance(text),
    );
  }
}
