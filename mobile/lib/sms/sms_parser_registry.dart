import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../core/util/dates.dart';
import 'bank_parsers.dart';
import 'parsed_sms.dart';
import 'sms_senders.dart';
import 'transaction_sms_parser.dart';

/// Picks the sender-specific parser, falling back to the generic one.
class SmsParserRegistry {
  SmsParserRegistry({List<TransactionSmsParser>? parsers, TransactionSmsParser? fallback})
    : parsers =
          parsers ??
          [HdfcSmsParser(), SbiSmsParser(), IciciSmsParser(), AxisSmsParser(), KotakSmsParser()],
      fallback = fallback ?? GenericSmsParser();

  final List<TransactionSmsParser> parsers;
  final TransactionSmsParser fallback;

  TransactionSmsParser parserFor(String sender) =>
      parsers.firstWhere((p) => p.supports(sender), orElse: () => fallback);

  ParsedSms? parse(String sender, String body, DateTime receivedAt) =>
      parserFor(sender).parse(sender, body, receivedAt);
}

/// `lowercase hex SHA-256("$sender\n$body\n$receivedAtMillis")`. Stored with
/// the transaction so the same SMS is never applied twice. The SMS body
/// itself is never stored.
String smsHash(String sender, String body, DateTime receivedAt) =>
    sha256.convert(utf8.encode('$sender\n$body\n${receivedAt.millisecondsSinceEpoch}')).toString();

/// `SHA-256(normalisedBody)`, the same for every copy of an SMS (live,
/// inbox, pasted). Bank SMS carry a reference, time or balance, so two real
/// payments don't share a text.
String smsContentHash(String sender, String body) => sha256
    .convert(utf8.encode(body.replaceAll(RegExp(r'\s+'), ' ').trim().toLowerCase()))
    .toString();

/// One SMS (live, from the inbox, or pasted) after parsing.
class CapturedSms {
  const CapturedSms({
    required this.body,
    required this.sender,
    required this.receivedAt,
    this.parsed,
  });

  final String body;
  final String sender;
  final DateTime receivedAt;

  /// Null when the text isn't a recognisable completed transaction.
  final ParsedSms? parsed;

  /// SMS: exact receive time. Notifications get re-posted with new times, so
  /// they hash on a 15-minute bucket instead.
  ///
  /// SMS hash on the bank code and text only (no time): the live copy, the
  /// inbox copy from "Import past SMS" and a pasted copy all match.
  String get hash => sender.startsWith('NOTIF:')
      ? smsHash(
          sender,
          body,
          DateTime.fromMillisecondsSinceEpoch(receivedAt.millisecondsSinceEpoch ~/ 900000 * 900000),
        )
      : smsContentHash(sender, body);
}

/// Splits pasted text into messages (blank-line separated; one per line if
/// there are no blank lines) and parses each.
///
/// A pasted SMS has no real receive time, so the hash uses 12:00 on the date
/// written in the message. Pasting the same text twice gives the same hash.
List<CapturedSms> parsePasted(String pasted, SmsParserRegistry registry, {DateTime? now}) {
  final normalised = pasted.replaceAll('\r\n', '\n').trim();
  if (normalised.isEmpty) return const [];
  // Blank lines separate messages. Without them, it's one message per line
  // only if every line has its own amount (a list); otherwise one multi-line SMS.
  final List<String> blocks;
  if (RegExp(r'\n\s*\n').hasMatch(normalised)) {
    blocks = normalised.split(RegExp(r'\n\s*\n'));
  } else {
    final lines = normalised.split('\n').where((l) => l.trim().isNotEmpty).toList();
    final amount = RegExp(r'(?:rs\.?|inr|₹)\s*\d', caseSensitive: false);
    blocks = lines.length > 1 && lines.every(amount.hasMatch) ? lines : [normalised];
  }
  final clock = now ?? DateTime.now();
  final out = <CapturedSms>[];
  final seen = <String>{};
  for (final raw in blocks) {
    final body = raw.trim();
    if (body.isEmpty || !seen.add(body)) continue;
    final sender = SmsSenders.senderForPaste(body);
    final firstPass = registry.parse(sender, body, clock);
    if (firstPass == null) {
      out.add(CapturedSms(body: body, sender: sender, receivedAt: clock));
      continue;
    }
    final day = parseApiDate(firstPass.transactionDate) ?? clock;
    final receivedAt = DateTime(day.year, day.month, day.day, 12);
    final parsed = registry.parse(sender, body, receivedAt) ?? firstPass;
    out.add(CapturedSms(body: body, sender: sender, receivedAt: receivedAt, parsed: parsed));
  }
  return out;
}
