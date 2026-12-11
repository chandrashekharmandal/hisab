import '../core/util/dates.dart';
import 'categories.dart';
import 'database.dart';
import 'ledger.dart';
import 'plan.dart';

/// One month in numbers, for the monthly report.
class MonthSummary {
  MonthSummary._(
    this.month,
    this.breakdown,
    this.daily,
    this.fromBanks,
    this.fromCards,
    this.biggest,
  );

  factory MonthSummary.of(YearMonth month, Iterable<Entry> monthEntries) {
    final list = monthEntries.where((e) => !e.needsReview).toList();
    final b = SpendBreakdown.of(list);
    final daily = List<int>.filled(month.lastDay.day, 0);
    var banks = 0;
    var cards = 0;
    final outgo = <Entry>[];
    for (final e in list) {
      final kind = EntryKind.fromId(e.kind);
      if (kind != EntryKind.spend && kind != EntryKind.loanEmi) continue;
      outgo.add(e);
      final d = DateTime.fromMillisecondsSinceEpoch(e.at);
      if (d.year == month.year && d.month == month.month) daily[d.day - 1] += e.amount;
      if (e.fromType == Holder.bank.id) banks += e.amount;
      if (e.fromType == Holder.card.id) cards += e.amount;
    }
    outgo.sort((a, c) => c.amount.compareTo(a.amount));
    return MonthSummary._(month, b, daily, banks, cards, outgo.take(5).toList());
  }

  final YearMonth month;
  final SpendBreakdown breakdown;

  /// Spends and EMIs per day of the month (index 0 = the 1st).
  final List<int> daily;

  /// Spends and EMIs paid from bank accounts / with credit cards.
  final int fromBanks;
  final int fromCards;

  /// The five largest spends or EMIs.
  final List<Entry> biggest;

  /// Spends and EMIs (not investments).
  int get spent => breakdown.total - invested;
  int get invested => breakdown.of(Category.investment);
  int get moneyIn => breakdown.income;

  /// Money in minus spent and invested (negative = spent more than came in).
  int get leftOver => moneyIn - spent - invested;

  /// Sectors by amount spent, investments left out.
  List<MapEntry<Category, int>> get sectors =>
      breakdown.ranked.where((e) => e.key != Category.investment).toList();
}

/// [count] months ending with [last], oldest first, from entries covering them.
List<MonthSummary> summarizeMonths(List<Entry> entries, YearMonth last, int count) {
  var first = last;
  for (var i = 1; i < count; i++) {
    first = first.previous;
  }
  final byMonth = <YearMonth, List<Entry>>{};
  for (final e in entries) {
    final m = YearMonth.of(DateTime.fromMillisecondsSinceEpoch(e.at));
    (byMonth[m] ??= []).add(e);
  }
  final out = <MonthSummary>[];
  for (var m = first; m.compareTo(last) <= 0; m = m.next) {
    out.add(MonthSummary.of(m, byMonth[m] ?? const []));
  }
  return out;
}

/// Percentage change from [before] to [now]; null when there's nothing to compare.
int? percentChange(int before, int now) =>
    before == 0 ? null : ((now - before) * 100 / before).round();
