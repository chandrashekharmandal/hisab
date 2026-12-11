import 'dart:convert';

import 'package:flutter/foundation.dart' show immutable, mapEquals;

import '../core/util/dates.dart';
import 'categories.dart';
import 'database.dart';
import 'ledger.dart';

/// Sectors you can plan money for: everything you spend on, plus investing.
const plannableCategories = [...Category.spendCategories, Category.investment];

/// How much you mean to spend in one month, and on what.
@immutable
class MonthPlan {
  const MonthPlan({this.income = 0, this.limits = const {}});

  /// Money you expect to have this month (salary and so on); 0 = not set.
  final int income;

  /// Planned amount per sector (paise). Sectors left out have no plan.
  final Map<Category, int> limits;

  int get planned => limits.values.fold(0, (a, b) => a + b);

  /// What's left of [income] after the plan (negative = planned too much).
  int get unplanned => income - planned;

  bool get isEmpty => income == 0 && limits.isEmpty;

  MonthPlan copyWith({int? income, Map<Category, int>? limits}) =>
      MonthPlan(income: income ?? this.income, limits: limits ?? this.limits);

  String toJson() => jsonEncode({
    'income': income,
    'limits': {for (final e in limits.entries) e.key.id: e.value},
  });

  static MonthPlan? fromJson(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final m = jsonDecode(raw);
      if (m is! Map) return null;
      final limits = <Category, int>{};
      final l = m['limits'];
      if (l is Map) {
        for (final e in l.entries) {
          final v = e.value;
          final c = Category.fromId('${e.key}');
          if (v is int && v > 0 && plannableCategories.contains(c)) limits[c] = v;
        }
      }
      final income = m['income'];
      return MonthPlan(income: income is int && income > 0 ? income : 0, limits: limits);
    } on FormatException {
      return null;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is MonthPlan && other.income == income && mapEquals(other.limits, limits);

  @override
  int get hashCode =>
      Object.hash(income, Object.hashAllUnordered(limits.entries.map((e) => (e.key, e.value))));
}

/// Where the money went in a month, by sector.
class SpendBreakdown {
  SpendBreakdown._(this.spent, this.income, this.entries);

  /// Counts spends, loan payments and investments; card bills and
  /// transfers only move money between your own accounts.
  factory SpendBreakdown.of(Iterable<Entry> entries) {
    final spent = <Category, int>{};
    final byCat = <Category, List<Entry>>{};
    var income = 0;
    for (final e in entries) {
      if (e.needsReview) continue;
      final kind = EntryKind.fromId(e.kind);
      final cat = switch (kind) {
        EntryKind.spend => Category.fromId(e.category),
        EntryKind.loanEmi => Category.emi,
        EntryKind.invest => Category.investment,
        EntryKind.income || EntryKind.cardBill || EntryKind.transfer => null,
      };
      if (kind == EntryKind.income) income += e.amount;
      if (cat == null) continue;
      spent[cat] = (spent[cat] ?? 0) + e.amount;
      (byCat[cat] ??= []).add(e);
    }
    return SpendBreakdown._(spent, income, byCat);
  }

  final Map<Category, int> spent;

  /// Money added this month.
  final int income;

  /// The entries behind each sector, newest first (as given).
  final Map<Category, List<Entry>> entries;

  int get total => spent.values.fold(0, (a, b) => a + b);

  int of(Category c) => spent[c] ?? 0;

  /// Spends still filed under "Other".
  List<Entry> get unsorted => entries[Category.other] ?? const [];

  /// Sectors by amount spent, largest first.
  List<MapEntry<Category, int>> get ranked =>
      spent.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

  /// A plan from this month's spending, each sector rounded up to [step].
  MonthPlan toPlan({int step = 50000}) => MonthPlan(
    income: income,
    limits: {
      for (final e in spent.entries)
        if (e.value > 0 && plannableCategories.contains(e.key))
          e.key: ((e.value + step - 1) ~/ step) * step,
    },
  );
}

/// Plans live in prefs as `plan.YYYY-MM`, so they need no tables of their own.
class PlanStore {
  PlanStore(this.ledger);

  final Ledger ledger;

  static String keyFor(YearMonth m) => 'plan.${m.toApi()}';

  Stream<MonthPlan?> watch(YearMonth m) => ledger.watchPref(keyFor(m)).map(MonthPlan.fromJson);

  Future<MonthPlan?> load(YearMonth m) async => MonthPlan.fromJson(await ledger.pref(keyFor(m)));

  Future<void> save(YearMonth m, MonthPlan plan) =>
      plan.isEmpty ? ledger.deletePref(keyFor(m)) : ledger.setPref(keyFor(m), plan.toJson());

  Future<void> clear(YearMonth m) => ledger.deletePref(keyFor(m));

  /// The newest plan made for a month before [m].
  Future<(YearMonth, MonthPlan)?> latestBefore(YearMonth m) async {
    final all = await ledger.prefsWithPrefix('plan.');
    (YearMonth, MonthPlan)? best;
    for (final e in all.entries) {
      final month = YearMonth.tryParse(e.key.substring('plan.'.length));
      final plan = MonthPlan.fromJson(e.value);
      if (month == null || plan == null || plan.isEmpty || month.compareTo(m) >= 0) continue;
      if (best == null || month.compareTo(best.$1) > 0) best = (month, plan);
    }
    return best;
  }

  /// Every saved plan, for backups.
  Future<Map<String, String>> exportAll() => ledger.prefsWithPrefix('plan.');
}
