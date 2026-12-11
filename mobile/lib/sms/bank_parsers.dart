import 'sms_senders.dart';
import 'transaction_sms_parser.dart';
import 'tx_enums.dart';

const _amt = r'(?<amount>\d[\d,]*(?:\.\d{1,2})?)';
const _rs = r'(?:rs\.?|inr|₹)\s?';
const _mask = r'[x*]*';

final class HdfcSmsParser extends BankSmsParser {
  HdfcSmsParser()
    : super(
        id: 'hdfc.v1',
        institution: 'HDFC Bank',
        senderCodes: SmsSenders.hdfc,
        patterns: [
          // Sent Rs.500.00 From HDFC Bank A/C *1234 To Swiggy On 08/11/26 Ref 123…
          SmsPattern(
            '^sent $_rs$_amt from hdfc bank a/c $_mask(?<last4>\\d{3,4}) '
            r'to (?<merchant>.+?) on (?<date>\d{1,2}/\d{1,2}/\d{2,4})'
            r'(?: ref (?<ref>\d{6,}))?',
            direction: TxDirection.debit,
            method: PaymentMethod.upi,
          ),
          // Rs.1200.00 debited from a/c **1234 on 08-11-26 to VPA x@y (UPI Ref No 6298…)
          SmsPattern(
            '$_rs$_amt debited from a/c $_mask(?<last4>\\d{3,4}) on '
            r'(?<date>[\d-]+) to vpa (?<merchant>\S+) \(upi ref no\.? (?<ref>\d+)\)',
            direction: TxDirection.debit,
            method: PaymentMethod.upi,
          ),
          // Rs.85000.00 credited to a/c XX1234 on 01-11-26 by a/c linked to VPA x@y (UPI Ref No …)
          SmsPattern(
            '$_rs$_amt credited to a/c $_mask(?<last4>\\d{3,4}) on '
            r'(?<date>[\d-]+) by a/c linked to vpa (?<merchant>\S+) '
            r'\(upi ref no\.? (?<ref>\d+)\)',
            direction: TxDirection.credit,
            method: PaymentMethod.upi,
          ),
          // Rs.2,499.00 spent on HDFC Bank Card x4321 at AMAZON on 2026-11-08
          SmsPattern(
            '$_rs$_amt spent on hdfc bank card $_mask(?<last4>\\d{4}) at '
            r'(?<merchant>.+?) on (?<date>[\d-/]+)',
            direction: TxDirection.debit,
            method: PaymentMethod.card,
          ),
        ],
      );
}

final class SbiSmsParser extends BankSmsParser {
  SbiSmsParser()
    : super(
        id: 'sbi.v1',
        institution: 'SBI',
        senderCodes: SmsSenders.sbi,
        patterns: [
          // Dear UPI user A/C X1234 debited by 250.0 on date 08Nov26 trf to ZOMATO Refno 3301…
          SmsPattern(
            'a/c $_mask(?<last4>\\d{3,4}) debited by $_amt on date '
            r'(?<date>\w+) trf to (?<merchant>.+?) refno (?<ref>\d+)',
            direction: TxDirection.debit,
            method: PaymentMethod.upi,
          ),
          // Dear SBI UPI User, ur A/cX1234 credited by Rs500 on 08Nov26 by (Ref no 3301…)
          SmsPattern(
            'a/c ?$_mask(?<last4>\\d{3,4}) credited by $_rs?$_amt on '
            r'(?:date )?(?<date>\w+)(?: by| trf from)? ?(?<merchant>[^(]*?)'
            r'\s*\(?ref ?no\.? ?(?<ref>\d+)',
            direction: TxDirection.credit,
            method: PaymentMethod.upi,
          ),
        ],
      );
}

final class IciciSmsParser extends BankSmsParser {
  IciciSmsParser()
    : super(
        id: 'icici.v1',
        institution: 'ICICI Bank',
        senderCodes: SmsSenders.icici,
        patterns: [
          // ICICI Bank Acct XX123 debited for Rs 450.00 on 08-Nov-26; AMAZON PAY credited. UPI:6298…
          SmsPattern(
            'acct $_mask(?<last4>\\d{3,4}) debited for $_rs$_amt on '
            r'(?<date>[\w-]+); (?<merchant>.+?) credited\. upi:(?<ref>\d+)',
            direction: TxDirection.debit,
            method: PaymentMethod.upi,
          ),
          // ICICI Bank Account XX123 credited:Rs. 1,000.00 on 08-Nov-26. Info NEFT-… Available Balance…
          SmsPattern(
            'acc(?:oun)?t $_mask(?<last4>\\d{3,4}) credited:? ?$_rs$_amt on '
            r'(?<date>[\w-]+)',
            direction: TxDirection.credit,
          ),
        ],
      );
}

final class AxisSmsParser extends BankSmsParser {
  AxisSmsParser()
    : super(
        id: 'axis.v1',
        institution: 'Axis Bank',
        senderCodes: SmsSenders.axis,
        patterns: [
          // INR 350.00 spent on Axis Bank Credit Card no. XX9876 at SWIGGY on 08-11-2026.
          SmsPattern(
            '$_rs$_amt spent on axis bank credit card no\\. $_mask'
            r'(?<last4>\d{4}) at (?<merchant>.+?) on (?<date>[\d-]+)',
            direction: TxDirection.debit,
            method: PaymentMethod.card,
          ),
          // INR 500.00 debited A/c no. XX1234 08-11-26 10:00:00 UPI/P2M/6298…/SWIGGY
          SmsPattern(
            '$_rs$_amt debited a/c no\\. $_mask(?<last4>\\d{4}),? '
            r'(?<date>\d{2}-\d{2}-\d{2,4}),?(?: [\d:]+)?,? upi/[a-z0-9]+/'
            r'(?<ref>\d+)/(?<merchant>[^\s/]+)',
            direction: TxDirection.debit,
            method: PaymentMethod.upi,
          ),
          // INR 500.00 credited to A/c no. XX1234 08-11-26 10:00:00 UPI/P2A/6298…/RAHUL
          SmsPattern(
            '$_rs$_amt credited to a/c no\\. $_mask(?<last4>\\d{4}),? '
            r'(?<date>\d{2}-\d{2}-\d{2,4}),?(?: [\d:]+)?,? upi/[a-z0-9]+/'
            r'(?<ref>\d+)/(?<merchant>[^\s/]+)',
            direction: TxDirection.credit,
            method: PaymentMethod.upi,
          ),
        ],
      );
}

final class KotakSmsParser extends BankSmsParser {
  KotakSmsParser()
    : super(
        id: 'kotak.v1',
        institution: 'Kotak Mahindra Bank',
        senderCodes: SmsSenders.kotak,
        patterns: [
          // Sent Rs.100.00 from Kotak Bank AC X5678 to rapido@upi on 08-11-26.UPI Ref 6298…
          SmsPattern(
            '^sent $_rs$_amt from kotak bank ac $_mask(?<last4>\\d{4}) to '
            r'(?<merchant>\S+) on (?<date>[\d-]+)\.\s?upi ref:? ?(?<ref>\d+)',
            direction: TxDirection.debit,
            method: PaymentMethod.upi,
          ),
          // Received Rs.500.00 in your Kotak Bank AC X5678 from abc@okicici on 08-11-26.UPI Ref:6298…
          SmsPattern(
            '^received $_rs$_amt in your kotak bank ac $_mask(?<last4>\\d{4}) '
            r'from (?<merchant>\S+) on (?<date>[\d-]+)\.\s?upi ref:? ?(?<ref>\d+)',
            direction: TxDirection.credit,
            method: PaymentMethod.upi,
          ),
        ],
      );
}

/// Fallback for any other bank sender. Institution comes from the sender
/// code, or from a bank name in the text.
final class GenericSmsParser extends BankSmsParser {
  GenericSmsParser() : super(id: 'generic.v1', institution: null, senderCodes: const {});

  @override
  bool supports(String sender) => true;

  static final _names = <RegExp, String>{
    RegExp(r'\bhdfc\b', caseSensitive: false): 'HDFC Bank',
    RegExp(r'\bicici\b', caseSensitive: false): 'ICICI Bank',
    RegExp(r'\baxis\b', caseSensitive: false): 'Axis Bank',
    RegExp(r'\bkotak\b', caseSensitive: false): 'Kotak Mahindra Bank',
    RegExp(r'\bsbi\b|state bank', caseSensitive: false): 'SBI',
    RegExp(r'\bidfc\b', caseSensitive: false): 'IDFC FIRST Bank',
    RegExp(r'\byes ?bank\b', caseSensitive: false): 'Yes Bank',
    RegExp(r'\bindusind\b', caseSensitive: false): 'IndusInd Bank',
    RegExp(r'\bpnb\b|punjab national', caseSensitive: false): 'PNB',
    RegExp(r'bank of baroda|\bbob\b', caseSensitive: false): 'Bank of Baroda',
    RegExp(r'\bcanara\b', caseSensitive: false): 'Canara Bank',
    RegExp(r'\bfederal bank\b', caseSensitive: false): 'Federal Bank',
  };

  @override
  String? institutionFor(String sender, String text) {
    final byCode = SmsSenders.others[SmsSenders.normalize(sender)];
    if (byCode != null) return byCode;
    for (final e in _names.entries) {
      if (e.key.hasMatch(text)) return e.value;
    }
    return null;
  }
}
