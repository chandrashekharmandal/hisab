import 'package:flutter/foundation.dart';

import '../core/money/money.dart';
import '../core/util/json.dart';
import 'tx_enums.dart';

/// Fields extracted from one bank SMS. [toJson] produces the `parsed` object
/// of `POST /ingestion/events`. The SMS body itself is never part of it.
@immutable
class ParsedSms {
  const ParsedSms({
    required this.parserId,
    required this.amount,
    required this.direction,
    this.transactionType,
    this.paymentMethod,
    this.lastFour,
    this.institution,
    this.merchant,
    this.referenceNumber,
    required this.transactionDate,
    this.counterpartyLastFour,
    this.availableBalance,
  });

  /// e.g. `hdfc.v1`; sent as the event's `parserId`.
  final String parserId;
  final Money amount;
  final TxDirection direction;

  /// Hint: EXPENSE / INCOME / ATM_WITHDRAWAL / CARD_PAYMENT / REFUND /
  /// INVESTMENT. Null lets the server default by direction.
  final TxType? transactionType;
  final PaymentMethod? paymentMethod;

  /// Last digits of the user's account or card (3–4 digits, as printed).
  final String? lastFour;
  final String? institution;
  final String? merchant;
  final String? referenceNumber;

  /// `YYYY-MM-DD`.
  final String transactionDate;

  /// For card bill payments: the card being paid.
  final String? counterpartyLastFour;
  final Money? availableBalance;

  JsonMap toJson() => {
    'amount': amount.toApi(),
    'direction': direction.api,
    'transactionType': transactionType?.api,
    'paymentMethod': paymentMethod?.api,
    'lastFour': lastFour,
    'institution': institution,
    'merchant': merchant,
    'referenceNumber': referenceNumber,
    'transactionDate': transactionDate,
    'counterpartyLastFour': counterpartyLastFour,
    'availableBalance': availableBalance?.toApi(),
  };

  @override
  String toString() => 'ParsedSms(${toJson()})';
}
