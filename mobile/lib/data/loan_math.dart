import 'dart:math' as math;

/// EMI and amortisation maths (reducing balance, monthly compounding).
/// Doubles are fine here: these are estimates, rounded to whole paise.
abstract final class LoanMath {
  static double _r(int rateBps) => rateBps / 10000 / 12;

  /// Monthly EMI for [principal] paise over [months] at [rateBps]
  /// (hundredths of a percent a year).
  static int emi(int principal, int rateBps, int months) {
    if (principal <= 0 || months <= 0) return 0;
    final r = _r(rateBps);
    if (r == 0) return (principal / months).ceil();
    final f = math.pow(1 + r, months).toDouble();
    return (principal * r * f / (f - 1)).round();
  }

  /// Interest for one month on [outstanding].
  static int monthlyInterest(int outstanding, int rateBps) =>
      outstanding <= 0 ? 0 : (outstanding * _r(rateBps)).round();

  /// EMIs left to clear [outstanding]; null if [emi] never covers the interest.
  static int? monthsLeft(int outstanding, int rateBps, int emi) {
    if (outstanding <= 0) return 0;
    if (emi <= 0) return null;
    final r = _r(rateBps);
    if (r == 0) return (outstanding / emi).ceil();
    final x = 1 - r * outstanding / emi;
    if (x <= 0) return null;
    // The EMI is rounded to the paisa, so allow a hair of slack before
    // counting an extra month.
    return (-math.log(x) / math.log(1 + r) - 0.01).ceil();
  }

  /// Total interest still to pay if [emi] is paid every month.
  static int? interestLeft(int outstanding, int rateBps, int emi) {
    var bal = outstanding;
    var total = 0;
    for (var i = 0; i < 1200 && bal > 0; i++) {
      final interest = monthlyInterest(bal, rateBps);
      final principal = emi - interest;
      if (principal <= 0) return null;
      total += interest;
      bal -= principal;
    }
    return bal > 0 ? null : total;
  }

  /// Year-by-year schedule.
  static List<ScheduleYear> schedule(int principal, int rateBps, int months, {int? emiOverride}) {
    final pay = emiOverride ?? emi(principal, rateBps, months);
    final out = <ScheduleYear>[];
    var bal = principal;
    var m = 0;
    while (bal > 0 && m < 1200) {
      var p = 0;
      var i = 0;
      for (var k = 0; k < 12 && bal > 0; k++, m++) {
        final interest = monthlyInterest(bal, rateBps);
        var principalPart = pay - interest;
        if (principalPart <= 0) return out;
        if (principalPart > bal) principalPart = bal;
        p += principalPart;
        i += interest;
        bal -= principalPart;
      }
      out.add(ScheduleYear(year: out.length + 1, principal: p, interest: i, balance: bal));
    }
    return out;
  }
}

class ScheduleYear {
  const ScheduleYear({
    required this.year,
    required this.principal,
    required this.interest,
    required this.balance,
  });

  final int year;
  final int principal;
  final int interest;
  final int balance;
}
