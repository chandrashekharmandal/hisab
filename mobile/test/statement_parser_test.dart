import 'package:flutter_test/flutter_test.dart';
import 'package:hisab/statement/statement_parser.dart';

// Layouts modelled on common Indian statements; every number is made up.
void main() {
  test('bank: withdrawal / deposit / balance columns with an opening balance', () {
    final s = StatementParser.parse(
      '''
HDFC BANK LTD
Account No : 50100012345678
Statement From : 01/11/2026 To : 30/11/2026
Opening Balance 25,000.00
Date Narration Chq./Ref.No. Value Dt Withdrawal Amt. Deposit Amt. Closing Balance
02/11/26 UPI-SWIGGY-SWIGGY@ICICI-ICIC0DC0099-631234567890 0000631234567890 02/11/26 450.00 24,550.00
03/11/26 NEFT CR-ACME TECHNOLOGIES PVT LTD-SALARY NOV 0000N312345678 03/11/26 85,000.00 1,09,550.00
05/11/26 ATW-512345XXXXXX1234-S1ANBG01-BANGALORE 0000000512 05/11/26 2,000.00 1,07,550.00
Closing Balance 1,07,550.00
'''
          .split('\n'),
    );
    expect(s.isCard, isFalse);
    expect(s.lastFour, '5678');
    expect(s.periodFrom, DateTime(2026, 11, 1));
    expect(s.periodTo, DateTime(2026, 11, 30));
    expect(s.opening, 2500000);
    expect(s.closing, 10755000);
    expect(s.rows.length, 3);
    expect(s.rows[0].amount, 45000);
    expect(s.rows[0].credit, isFalse);
    expect(s.rows[0].description, startsWith('UPI-SWIGGY'));
    expect(s.rows[1].amount, 8500000);
    expect(s.rows[1].credit, isTrue);
    expect(s.rows[2].credit, isFalse);
    expect(s.rows.every((r) => r.sureOfDirection), isTrue);
    expect(s.closingFigure, 10755000);
    expect(s.endDate, DateTime(2026, 11, 30));
  });

  test('bank: dd Mon yyyy dates, wrapped narrations, balance decides direction', () {
    final s = StatementParser.parse(
      '''
State Bank of India
Account Number XXXXXXX1234
Account Statement from 1 Nov 2026 to 30 Nov 2026
Balance as on 1 Nov 2026 : 10,000.00
Txn Date Value Date Description Ref No Debit Credit Balance
4 Nov 2026 4 Nov 2026 TO TRANSFER-UPI/DR/631299999999/ZOMATO 1,234.50 8,765.50
LTD/YESB/zomato@ybl
9 Nov 2026 9 Nov 2026 BY TRANSFER-UPI/CR/631288888888/RAHUL 500.00 9,265.50
'''
          .split('\n'),
    );
    expect(s.rows.length, 2);
    expect(s.lastFour, '1234');
    expect(s.rows[0].description, contains('ZOMATO'));
    expect(s.rows[0].description, contains('zomato@ybl'));
    expect(s.rows[0].credit, isFalse);
    expect(s.rows[1].credit, isTrue);
    expect(s.rows[1].sureOfDirection, isTrue);
    expect(s.closingFigure, 926550);
  });

  test('card: Cr marks, total and minimum due, statement date', () {
    final s = StatementParser.parse(
      '''
ICICI Bank Credit Card Statement
Card Number 4315XXXXXXXX9876
Statement Date 18/11/2026 Payment Due Date 06/12/2026
Total Amount Due ₹12,345.67 Minimum Amount Due ₹620.00
Date SerNo. Transaction Details Reward Points Amount (in ₹)
21/10/2026 1234567890 AMAZON PAY INDIA BANGALORE IN 25 2,499.00
25/10/2026 1234567891 BBPS PAYMENT RECEIVED - THANK YOU 0 5,000.00 CR
02/11/2026 1234567892 SWIGGY BANGALORE IN 4 389.50
10/11/2026 1234567893 AMAZON REFUND 0 299.00 Cr
'''
          .split('\n'),
    );
    expect(s.isCard, isTrue);
    expect(s.lastFour, '9876');
    expect(s.totalDue, 1234567);
    expect(s.minDue, 62000);
    expect(s.periodTo, DateTime(2026, 11, 18));
    expect(s.rows.length, 4);
    expect(s.rows[0].amount, 249900);
    expect(s.rows[0].credit, isFalse);
    expect(s.rows[1].credit, isTrue);
    expect(s.rows[2].amount, 38950);
    expect(s.rows[3].credit, isTrue);
    expect(s.closingFigure, 1234567);
  });

  test('headers, totals and page footers are not rows', () {
    final s = StatementParser.parse(
      '''
01/11/2026 Opening Balance 1,000.00
02/11/2026 UPI/DR/1234/SHOP 100.00 900.00
Page 1 of 3
Total 100.00 0.00
'''
          .split('\n'),
    );
    expect(s.rows.length, 1);
  });

  test('bank: one cell per line (Axis style), dashed dates in the period, Ref# lines', () {
    // Made-up account, people and amounts, laid out the way pdfium reads the PDF.
    final s = StatementParser.parse(
      '''
JOHN DOE
Scheme: SAVINGS ACCOUNT
Statement of Axis Account No: 911010012345678 for the period (From: 07-06-2026 To: 07-12-2026)
Tran Date Chq No Particulars Debit Credit Balance Init.
Br
OPENING BALANCE 1000.00
08-06-2026
ACH-DR-Indian Clearing Corp0000ABCDEF123456
 
200.00 800.00 1111
09-06-2026
UPI/P2M/123456789012/TEA STALL /NO
REM/AXIS BANK 20.00 780.00 1111
30-06-2026
NEFT/ABCD0001234/ACME PRIVATE/JP MORGAN
BANK/ACME PRIVATE
 
5000.00 5780.00
248
05-07-2026
CreditCard Payment XX 1234
Ref#Z785ABC359YY8Q
 
1500.50 4279.50 1111
09-07-2026
ACH-CR-SOME DIVIDEND 2025-26-NACH123456789 .55 4280.05 2567
TRANSACTION TOTAL
 
1720.50
 
5000.55
CLOSING BALANCE 4280.05
Unless the constituent notifies the bank immediately of any discrepancy
he/she has found the account correct.
++++ End of Statement ++++
'''
          .split('\n'),
    );
    expect(s.isCard, isFalse);
    expect(s.lastFour, '5678');
    expect(s.periodFrom, DateTime(2026, 6, 7));
    expect(s.periodTo, DateTime(2026, 12, 7));
    expect(s.endDate, DateTime(2026, 12, 7));
    expect(s.opening, 100000);
    expect(s.closingFigure, 428005);
    expect(s.rows.map((r) => r.amount), [20000, 2000, 500000, 150050, 55]);
    expect(s.rows.map((r) => r.credit), [false, false, true, false, true]);
    expect(s.rows.every((r) => r.sureOfDirection), isTrue);
    expect(s.rows[1].description, 'UPI/P2M/123456789012/TEA STALL /NO REM/AXIS BANK');
    expect(s.rows[3].description, startsWith('CreditCard Payment XX 1234 Ref#'));
    expect(s.rows.last.description, isNot(contains('constituent')));
    expect(s.moneyIn, 500055);
    expect(s.moneyOut, 172050);
  });
}
