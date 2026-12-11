import 'package:flutter_test/flutter_test.dart';
import 'package:hisab/core/money/money.dart';

void main() {
  group('Money.parse', () {
    test('API strings', () {
      expect(Money.parse('450.00').paise, 45000);
      expect(Money.parse('0.05').paise, 5);
      expect(Money.parse('0.5').paise, 50);
      expect(Money.parse('12').paise, 1200);
      expect(Money.parse('.75').paise, 75);
      expect(Money.parse('-1234.56').paise, -123456);
      expect(Money.parse('+7.10').paise, 710);
      expect(Money.parse('0').isZero, isTrue);
      expect(Money.parse('007.00').paise, 700);
    });

    test('values that would lose precision as doubles stay exact', () {
      // 0.1 + 0.2 != 0.3 in binary floating point.
      expect((Money.parse('0.10') + Money.parse('0.20')), Money.parse('0.30'));
      expect(Money.parse('999999999999.99').paise, 99999999999999);
      expect(Money.parse('999999999999.99').toApi(), '999999999999.99');
    });

    test('rejects malformed input', () {
      for (final bad in ['', '.', '-', '1.234', '1,000', 'abc', '1.2.3', '₹5', '1e5']) {
        expect(() => Money.parse(bad), throwsFormatException, reason: bad);
      }
      expect(() => Money.parse('1234567890123.00'), throwsFormatException);
      expect(Money.tryParse('x'), isNull);
      expect(Money.tryParse(null), isNull);
    });

    test('grouping and currency prefixes when allowed', () {
      expect(Money.parse('1,20,000.50', allowGrouping: true).paise, 12000050);
      expect(Money.parse('Rs. 2,499', allowGrouping: true).paise, 249900);
      expect(Money.parse('INR 350.00', allowGrouping: true).paise, 35000);
      expect(Money.parse('₹250', allowGrouping: true).paise, 25000);
    });

    test('fromJson accepts strings and integers', () {
      expect(Money.fromJson('450.00'), const Money(45000));
      expect(Money.fromJson(450), const Money(45000));
      expect(Money.fromJson(null), isNull);
    });
  });

  group('format', () {
    test('Indian grouping with rupee symbol', () {
      expect(Money.parse('120000.50').format(), '₹1,20,000.50');
      expect(Money.parse('0.05').format(), '₹0.05');
      expect(Money.parse('999').format(), '₹999.00');
      expect(Money.parse('1000').format(), '₹1,000.00');
      expect(Money.parse('12345678.9').format(), '₹1,23,45,678.90');
      expect(Money.parse('100000000000').format(), '₹1,00,00,00,00,000.00');
      expect(Money.zero.format(), '₹0.00');
    });

    test('negative and signed', () {
      expect(Money.parse('-450').format(), '-₹450.00');
      expect(Money.parse('-0.05').format(), '-₹0.05');
      expect(Money.parse('450').format(showPlus: true), '+₹450.00');
      expect(Money.parse('450').format(symbol: false), '450.00');
    });

    test('wire format and input text', () {
      expect(Money.parse('450').toApi(), '450.00');
      expect(Money.parse('-0.05').toApi(), '-0.05');
      expect(Money.parse('450').toInputText(), '450');
      expect(Money.parse('450.5').toInputText(), '450.50');
    });

    test('compact labels', () {
      expect(Money.parse('950').formatCompact(), '₹950');
      expect(Money.parse('12500').formatCompact(), '₹12.5K');
      expect(Money.parse('120000').formatCompact(), '₹1.2L');
      expect(Money.parse('34000000').formatCompact(), '₹3.4Cr');
      expect(Money.parse('-2000').formatCompact(), '-₹2K');
    });

    test('groupIndian', () {
      expect(Money.groupIndian(0), '0');
      expect(Money.groupIndian(100000), '1,00,000');
      expect(Money.groupIndian(-1234567), '-12,34,567');
    });
  });

  test('arithmetic and comparison', () {
    final a = Money.parse('100.10');
    final b = Money.parse('0.15');
    expect((a - b).toApi(), '99.95');
    expect((-a).isNegative, isTrue);
    expect(a > b, isTrue);
    expect(Money.sum([a, b, b]).toApi(), '100.40');
  });

  test('Percent', () {
    final p = Percent.fromJson('9.63')!;
    expect(p.hundredths, 963);
    expect(p.format(), '9.63%');
    expect(p.fraction, closeTo(0.0963, 1e-9));
    expect(Percent.fromJson(null), isNull);
  });
}
