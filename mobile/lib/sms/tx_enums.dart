/// Classification hints produced by the SMS parsers.
enum TxDirection {
  debit('DEBIT', 'Debit'),
  credit('CREDIT', 'Credit');

  const TxDirection(this.api, this.label);
  final String api;
  final String label;

  static TxDirection fromApi(String? v) => v == 'CREDIT' ? TxDirection.credit : TxDirection.debit;
}

enum TxType {
  expense('EXPENSE', 'Expense'),
  income('INCOME', 'Income'),
  refund('REFUND', 'Refund'),
  transfer('TRANSFER', 'Transfer'),
  cardPayment('CARD_PAYMENT', 'Card payment'),
  investment('INVESTMENT', 'Investment'),
  atmWithdrawal('ATM_WITHDRAWAL', 'ATM withdrawal');

  const TxType(this.api, this.label);
  final String api;
  final String label;

  static TxType fromApi(String? v) =>
      values.firstWhere((t) => t.api == v, orElse: () => TxType.expense);
}

enum PaymentMethod {
  upi('UPI', 'UPI'),
  card('CARD', 'Card'),
  netbanking('NETBANKING', 'Net banking'),
  neftImpsRtgs('NEFT_IMPS_RTGS', 'NEFT / IMPS / RTGS'),
  autopay('AUTOPAY', 'Autopay'),
  atm('ATM', 'ATM'),
  cash('CASH', 'Cash'),
  wallet('WALLET', 'Wallet'),
  other('OTHER', 'Other');

  const PaymentMethod(this.api, this.label);
  final String api;
  final String label;

  static PaymentMethod? fromApi(String? v) {
    for (final m in values) {
      if (m.api == v) return m;
    }
    return null;
  }
}
