import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisab/sms/parsed_sms.dart';
import 'package:hisab/sms/sms_parser_registry.dart';
import 'package:hisab/sms/sms_senders.dart';

/// Expected values for one SMS. Null fields are asserted to be null.
class Expect {
  const Expect({
    required this.amount,
    required this.direction,
    required this.type,
    required this.method,
    required this.lastFour,
    required this.institution,
    required this.merchant,
    required this.ref,
    required this.date,
    this.parserId,
    this.counterparty,
    this.balance,
  });

  final String amount;
  final String direction;
  final String type;
  final String method;
  final String? lastFour;
  final String? institution;
  final String? merchant;
  final String? ref;
  final String date;
  final String? parserId;
  final String? counterparty;
  final String? balance;
}

void expectParsed(ParsedSms? p, Expect e) {
  expect(p, isNotNull, reason: 'should parse');
  final j = p!.toJson();
  expect(j['amount'], e.amount, reason: 'amount');
  expect(j['direction'], e.direction, reason: 'direction');
  expect(j['transactionType'], e.type, reason: 'transactionType');
  expect(j['paymentMethod'], e.method, reason: 'paymentMethod');
  expect(j['lastFour'], e.lastFour, reason: 'lastFour');
  expect(j['institution'], e.institution, reason: 'institution');
  expect(j['merchant'], e.merchant, reason: 'merchant');
  expect(j['referenceNumber'], e.ref, reason: 'referenceNumber');
  expect(j['transactionDate'], e.date, reason: 'transactionDate');
  expect(j['counterpartyLastFour'], e.counterparty, reason: 'counterparty');
  expect(j['availableBalance'], e.balance, reason: 'availableBalance');
  if (e.parserId != null) expect(p.parserId, e.parserId, reason: 'parserId');
}

void main() {
  final registry = SmsParserRegistry();
  // Received 8 Nov 2026, 10:00 device time.
  final received = DateTime(2026, 11, 8, 10);
  ParsedSms? parse(String sender, String body) => registry.parse(sender, body, received);

  group('repo-root tests/parser.test.ts samples', () {
    test('1. HDFC UPI "Sent … To Swiggy"', () {
      expectParsed(
        parse(
          'VM-HDFCBK',
          'Sent Rs.500.00 From HDFC Bank A/C *1234 To Swiggy On 08/11/26 Ref '
              '123456789012 Not You? Call 18002586161',
        ),
        const Expect(
          amount: '500.00',
          direction: 'DEBIT',
          type: 'EXPENSE',
          method: 'UPI',
          lastFour: '1234',
          institution: 'HDFC Bank',
          merchant: 'Swiggy',
          ref: '123456789012',
          date: '2026-11-08',
          parserId: 'hdfc.v1',
        ),
      );
    });

    test('2. HDFC debit to VPA', () {
      expectParsed(
        parse(
          'JD-HDFCBK-S',
          'Rs.1200.00 debited from a/c **1234 on 08-11-26 to VPA merchant@okaxis '
              '(UPI Ref No 629812345678). Not you? Call 1800...',
        ),
        const Expect(
          amount: '1200.00',
          direction: 'DEBIT',
          type: 'EXPENSE',
          method: 'UPI',
          lastFour: '1234',
          institution: 'HDFC Bank',
          merchant: 'merchant@okaxis',
          ref: '629812345678',
          date: '2026-11-08',
        ),
      );
    });

    test('3. SBI UPI "trf to ZOMATO"', () {
      expectParsed(
        parse(
          'VK-SBIUPI',
          'Dear UPI user A/C X1234 debited by 250.0 on date 08Nov26 trf to ZOMATO '
              'Refno 330123456789. If not u? call 1800111109. -SBI',
        ),
        const Expect(
          amount: '250.00',
          direction: 'DEBIT',
          type: 'EXPENSE',
          method: 'UPI',
          lastFour: '1234',
          institution: 'SBI',
          merchant: 'ZOMATO',
          ref: '330123456789',
          date: '2026-11-08',
          parserId: 'sbi.v1',
        ),
      );
    });

    test('4. ICICI "; AMAZON PAY credited" (3-digit account)', () {
      expectParsed(
        parse(
          'AX-ICICIB',
          'ICICI Bank Acct XX123 debited for Rs 450.00 on 08-Nov-26; AMAZON PAY '
              'credited. UPI:629812345679. Call 18002662 for dispute. SMS BLOCK '
              '123 to 9215676766.',
        ),
        const Expect(
          amount: '450.00',
          direction: 'DEBIT',
          type: 'EXPENSE',
          method: 'UPI',
          lastFour: '123',
          institution: 'ICICI Bank',
          merchant: 'AMAZON PAY',
          ref: '629812345679',
          date: '2026-11-08',
          parserId: 'icici.v1',
        ),
      );
    });

    test('5. HDFC card spend', () {
      expectParsed(
        parse(
          'VM-HDFCBK',
          'Rs.2,499.00 spent on HDFC Bank Card x4321 at AMAZON on 2026-11-08 Not '
              'You? Call 18002586161',
        ),
        const Expect(
          amount: '2499.00',
          direction: 'DEBIT',
          type: 'EXPENSE',
          method: 'CARD',
          lastFour: '4321',
          institution: 'HDFC Bank',
          merchant: 'AMAZON',
          ref: null,
          date: '2026-11-08',
        ),
      );
    });

    test('6. Axis credit card spend with available limit', () {
      expectParsed(
        parse(
          'AX-AXISBK',
          'INR 350.00 spent on Axis Bank Credit Card no. XX9876 at SWIGGY on '
              '08-11-2026. Avl Lmt INR 1,20,000.',
        ),
        const Expect(
          amount: '350.00',
          direction: 'DEBIT',
          type: 'EXPENSE',
          method: 'CARD',
          lastFour: '9876',
          institution: 'Axis Bank',
          merchant: 'SWIGGY',
          ref: null,
          date: '2026-11-08',
          balance: '120000.00',
          parserId: 'axis.v1',
        ),
      );
    });

    test('7. UPI autopay (generic sender)', () {
      expectParsed(
        parse(
          'VM-IDFCFB',
          'Rs 199.00 has been debited from your account XX1234 for NETFLIX via '
              'UPI-Autopay on 07-11-26. Ref 112233445566',
        ),
        const Expect(
          amount: '199.00',
          direction: 'DEBIT',
          type: 'EXPENSE',
          method: 'AUTOPAY',
          lastFour: '1234',
          institution: 'IDFC FIRST Bank',
          merchant: 'NETFLIX',
          ref: '112233445566',
          date: '2026-11-07',
          parserId: 'generic.v1',
        ),
      );
    });

    test('8. EMI debit ignores the loan account number', () {
      expectParsed(
        parse(
          'JD-CANBNK',
          'EMI of Rs 5,000.00 for Loan A/c 12345678 has been debited from A/c '
              'XX1234 on 05-11-26. Info: BAJAJ FIN EMI',
        ),
        const Expect(
          amount: '5000.00',
          direction: 'DEBIT',
          type: 'EXPENSE',
          method: 'AUTOPAY',
          lastFour: '1234',
          institution: 'Canara Bank',
          merchant: 'BAJAJ FIN EMI',
          ref: null,
          date: '2026-11-05',
        ),
      );
    });

    test('9. HDFC salary credit via UPI', () {
      expectParsed(
        parse(
          'VM-HDFCBK',
          'Rs.85000.00 credited to a/c XX1234 on 01-11-26 by a/c linked to VPA '
              'gale.agency@hdfc (UPI Ref No 630112233445). Salary',
        ),
        const Expect(
          amount: '85000.00',
          direction: 'CREDIT',
          type: 'INCOME',
          method: 'UPI',
          lastFour: '1234',
          institution: 'HDFC Bank',
          merchant: 'gale.agency@hdfc',
          ref: '630112233445',
          date: '2026-11-01',
        ),
      );
    });

    test('10. "Paid ₹250 to Zomato" without a date uses the receive date', () {
      expectParsed(
        parse(
          'VM-HDFCBK',
          'Paid ₹250 to Zomato using HDFC Bank XX1234. UPI transaction ID '
              '412345678901',
        ),
        const Expect(
          amount: '250.00',
          direction: 'DEBIT',
          type: 'EXPENSE',
          method: 'UPI',
          lastFour: '1234',
          institution: 'HDFC Bank',
          merchant: 'Zomato',
          ref: '412345678901',
          date: '2026-11-08',
        ),
      );
    });

    test('11. Kotak UPI send', () {
      expectParsed(
        parse(
          'VM-KOTAKB',
          'Sent Rs.100.00 from Kotak Bank AC X5678 to rapido@upi on 08-11-26.UPI '
              'Ref 629899887766. Not you, kotak.com/fraud',
        ),
        const Expect(
          amount: '100.00',
          direction: 'DEBIT',
          type: 'EXPENSE',
          method: 'UPI',
          lastFour: '5678',
          institution: 'Kotak Mahindra Bank',
          merchant: 'rapido@upi',
          ref: '629899887766',
          date: '2026-11-08',
          parserId: 'kotak.v1',
        ),
      );
    });

    test('12. IMPS credit from a person', () {
      expectParsed(
        parse(
          'AD-PNBSMS',
          'Your a/c XX1234 is credited with Rs.1,000.00 on 06-11-26 by IMPS Ref '
              'no 631012345678 from RAHUL SHARMA',
        ),
        const Expect(
          amount: '1000.00',
          direction: 'CREDIT',
          type: 'INCOME',
          method: 'NEFT_IMPS_RTGS',
          lastFour: '1234',
          institution: 'PNB',
          merchant: 'RAHUL SHARMA',
          ref: '631012345678',
          date: '2026-11-06',
        ),
      );
    });
  });

  group('transaction types', () {
    test('card bill payment from a bank account (debit leg)', () {
      expectParsed(
        parse(
          'AX-AXISBK',
          'Rs 14,450.00 debited from A/c XX1234 on 07-11-26 towards payment of '
              'Credit Card XX9876. Ref 556677889900. -Axis Bank',
        ),
        const Expect(
          amount: '14450.00',
          direction: 'DEBIT',
          type: 'CARD_PAYMENT',
          method: 'OTHER',
          lastFour: '1234',
          institution: 'Axis Bank',
          merchant: null,
          ref: '556677889900',
          date: '2026-11-07',
          counterparty: '9876',
        ),
      );
    });

    test('card bill payment received (card leg)', () {
      expectParsed(
        parse(
          'VM-HDFCBK',
          'Payment of Rs 14,450.00 has been received on your HDFC Bank Credit '
              'Card XX4321 on 07-11-26. Thank you.',
        ),
        const Expect(
          amount: '14450.00',
          direction: 'CREDIT',
          type: 'CARD_PAYMENT',
          method: 'OTHER',
          lastFour: '4321',
          institution: 'HDFC Bank',
          merchant: null,
          ref: null,
          date: '2026-11-07',
        ),
      );
    });

    test('ATM withdrawal with available balance', () {
      expectParsed(
        parse(
          'VM-ATMSBI',
          'Rs.5,000.00 withdrawn at ATM S1AW123 from A/c XX1234 on 08-11-26. '
              'Avl Bal Rs.20,000.00 -SBI',
        ),
        const Expect(
          amount: '5000.00',
          direction: 'DEBIT',
          type: 'ATM_WITHDRAWAL',
          method: 'ATM',
          lastFour: '1234',
          institution: 'SBI',
          merchant: null,
          ref: null,
          date: '2026-11-08',
          balance: '20000.00',
        ),
      );
    });

    test('refund credit', () {
      expectParsed(
        parse(
          'AX-ICICIB',
          'Refund of Rs 499.00 for your AMAZON order has been credited to your '
              'ICICI Bank Acct XX123 on 09-11-26. Ref 778899001122',
        ),
        const Expect(
          amount: '499.00',
          direction: 'CREDIT',
          type: 'REFUND',
          method: 'OTHER',
          lastFour: '123',
          institution: 'ICICI Bank',
          merchant: 'AMAZON',
          ref: '778899001122',
          date: '2026-11-09',
        ),
      );
    });

    test('salary by NEFT', () {
      expectParsed(
        parse(
          'AX-AXISBK',
          'Dear Customer, your A/c XX1234 has been credited with Rs 1,25,000.00 '
              'on 31-10-26 towards SALARY by NEFT from ACME TECH PVT LTD. Ref '
              'NEFT123456789',
        ),
        const Expect(
          amount: '125000.00',
          direction: 'CREDIT',
          type: 'INCOME',
          method: 'NEFT_IMPS_RTGS',
          lastFour: '1234',
          institution: 'Axis Bank',
          merchant: 'ACME TECH PVT LTD',
          ref: 'NEFT123456789',
          date: '2026-10-31',
        ),
      );
    });

    test('Axis UPI P2M layout', () {
      expectParsed(
        parse(
          'AX-AXISBK-S',
          'INR 500.00 debited A/c no. XX1234 08-11-26 10:00:00 '
              'UPI/P2M/629811112222/SWIGGY Not you? SMS BLOCKUPI to 919951860002',
        ),
        const Expect(
          amount: '500.00',
          direction: 'DEBIT',
          type: 'EXPENSE',
          method: 'UPI',
          lastFour: '1234',
          institution: 'Axis Bank',
          merchant: 'SWIGGY',
          ref: '629811112222',
          date: '2026-11-08',
        ),
      );
    });

    test('SIP debit is an investment', () {
      final p = parse(
        'VM-HDFCBK',
        'Rs 5,000.00 debited from A/c XX1234 on 05-11-26 for SIP - HDFC MUTUAL '
            'FUND via NACH. Ref 998877665544',
      );
      expect(p?.toJson()['transactionType'], 'INVESTMENT');
      expect(p?.toJson()['paymentMethod'], 'AUTOPAY');
    });
  });

  group('messages that must be ignored', () {
    const ignored = {
      'OTP for a card purchase':
          '123456 is your OTP for txn of Rs 2,499.00 at AMAZON on HDFC Bank card '
          'xx4321. Valid for 10 mins. Do not share with anyone.',
      'OTP for a UPI payment':
          'Dear Customer, use OTP 482913 to complete your UPI payment of Rs 500. '
          'Do not share.',
      'pre-approved loan promotion':
          'Get a Pre-approved Personal Loan of Rs 5,00,000 credited instantly! '
          'Apply now: http://hdfc.bank/pl T&C apply',
      'cashback offer':
          'Flat 10% cashback up to Rs 150 on Swiggy orders with your ICICI Bank '
          'Credit Card. Offer valid till 30-11-26. T&C',
      'balance enquiry (SBI)':
          'Available balance in A/c XX1234 is Rs 45,230.50 as on 08-11-26. -SBI',
      'balance enquiry (Kotak)':
          'Your A/c XX5678 has a balance of INR 12,000.00 as of 08-Nov-26 10:00. '
          'Kotak Bank',
      'declined card transaction':
          'Your transaction of Rs 1,200.00 at FLIPKART using HDFC Bank Card xx4321 '
          'has been declined due to insufficient balance.',
      'failed UPI transaction':
          'UPI transaction of Rs 300.00 to zomato@hdfcbank failed. Amount if '
          'debited will be refunded in 3 working days. -SBI',
      'UPI collect request':
          'rapido@ybl has requested money of Rs 150.00 from you on Google Pay. '
          'Pay only if you know the requester.',
      'UPI collect request (Kotak)':
          'Kotak: You have a UPI collect request of Rs 999.00 from merchant@paytm. '
          'Approve only if you know the merchant.',
      'future autopay debit':
          'Rs 199.00 will be debited from your A/c XX1234 on 10-11-26 towards '
          'NETFLIX UPI Autopay mandate. -HDFC Bank',
      'card statement (amount due)':
          'Your HDFC Bank Credit Card xx4321 statement: Total amt due Rs '
          '14,450.00, Min amt due Rs 720.00, due by 07-12-26.',
      'EMI reminder':
          'Reminder: EMI of Rs 5,000 for Loan A/c XX5678 is due on 05-12-26. '
          'Maintain sufficient balance.',
    };
    ignored.forEach((name, body) {
      test(name, () {
        expect(parse('VM-HDFCBK', body), isNull);
        expect(parse('VM-UNKNWN', body), isNull);
      });
    });
  });

  group('senders', () {
    test('normalises DLT headers', () {
      expect(SmsSenders.normalize('VM-HDFCBK-S'), 'HDFCBK');
      expect(SmsSenders.normalize('hdfcbk'), 'HDFCBK');
      expect(SmsSenders.isBank('AX-AXISBK'), isTrue);
      expect(SmsSenders.isBank('+919876543210'), isFalse);
      expect(SmsSenders.isBank('VM-SWIGGY'), isFalse);
    });

    test('routes to the sender-specific parser', () {
      expect(registry.parserFor('VM-HDFCBK').id, 'hdfc.v1');
      expect(registry.parserFor('VK-SBIUPI').id, 'sbi.v1');
      expect(registry.parserFor('AX-ICICIB').id, 'icici.v1');
      expect(registry.parserFor('AX-AXISBK').id, 'axis.v1');
      expect(registry.parserFor('VM-KOTAKB').id, 'kotak.v1');
      expect(registry.parserFor('VM-IDFCFB').id, 'generic.v1');
    });
  });

  group('dedupe hash', () {
    test('smsHash is lowercase hex SHA-256 of sender, body and millis', () {
      const body = 'Rs.1200.00 debited from a/c **1234';
      final at = DateTime.utc(2026, 11, 8, 9);
      final hash = smsHash('VM-HDFCBK', body, at);
      final expected = sha256
          .convert(utf8.encode('VM-HDFCBK\n$body\n${at.millisecondsSinceEpoch}'))
          .toString();
      expect(hash, expected);
      expect(hash, matches(RegExp(r'^[0-9a-f]{64}$')));
    });

    test('pasted text splits into messages and hashes deterministically', () {
      const pasted = '''
Sent Rs.500.00 From HDFC Bank A/C *1234 To Swiggy On 08/11/26 Ref 123456789012

123456 is your OTP for txn of Rs 2,499.00. Do not share.

Paid ₹250 to Zomato using HDFC Bank XX1234. UPI transaction ID 412345678901
''';
      final a = parsePasted(pasted, registry, now: received);
      final b = parsePasted(pasted, registry, now: received.add(const Duration(hours: 5)));
      expect(a, hasLength(3));
      expect(a[0].parsed?.merchant, 'Swiggy');
      expect(a[1].parsed, isNull);
      expect(a[2].parsed, isNotNull);
      expect(a[0].hash, b[0].hash);
    });
  });

  group('real-world tails and links never become the merchant', () {
    test('Axis UPI with comma dates and "Not you? SMS BLOCKUPI ... to <helpline>"', () {
      final p = parse(
        'JX-AXISBK-S',
        'INR 40.00 debited\nA/c no. XX0167\n08-11-26, 10:15:30\nUPI/P2M/631234567890/SWIGGY LIMITED\n'
            'Not you? SMS BLOCKUPI Cust ID to 919951860002\nAxis Bank',
      );
      expect(p?.lastFour, '0167');
      expect(p?.merchant, 'SWIGGY');
      expect(p?.paymentMethod?.api, 'UPI');
    });

    test('unknown layout with a helpline tail falls back to no merchant, not the number', () {
      final p = parse(
        'AD-AXISBK-S',
        'Rs 35000 debited from A/c XX0167 on 03-11-26. Not you? SMS BLOCKUPI Cust ID to '
            '919951860002 Axis Bank',
      );
      expect(p, isNotNull);
      expect(p!.merchant, isNull);
    });

    test('autopay SMS with a link does not use the link as merchant', () {
      final p = parse(
        'BP-ICICIT-S',
        'Rs 90,000.00 debited from ICICI Bank Acct XX5001 on 01-Nov-26 towards AutoPay Ref 18171328393. '
            'To manage mandates visit https://icici.co/mandate',
      );
      expect(p?.amount.toApi(), '90000.00');
      expect(
        p?.merchant == null || !p!.merchant!.toLowerCase().contains('http'),
        isTrue,
        reason: 'got ${p?.merchant}',
      );
    });

    test('generic UPI path names the payee for any bank', () {
      final p = parse(
        'BP-ICICIT-S',
        'ICICI Bank Acct XX5001 debited for Rs 120.00 on 05-Nov-26; UPI/P2M/134535726380/ZEPTO MARKETPLACE. '
            'Call 18002662 for dispute.',
      );
      expect(p?.merchant, 'ZEPTO MARKETPLACE');
    });
  });
}
