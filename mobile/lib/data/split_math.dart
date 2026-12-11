/// Pure maths for splitting bills. All amounts are paise (int).
library;

enum SplitMethod {
  equal('equal', 'Equally', '='),
  exact('exact', 'Exact amounts', '₹'),
  percent('percent', 'Percentages', '%'),
  shares('shares', 'Shares', '×'),
  adjust('adjust', 'Adjustment', '±');

  const SplitMethod(this.id, this.label, this.symbol);
  final String id;
  final String label;
  final String symbol;

  static SplitMethod fromId(String? id) =>
      values.firstWhere((m) => m.id == id, orElse: () => SplitMethod.equal);
}

/// One person's input for a split.
class SplitInput {
  const SplitInput(this.personId, {this.included = true, this.value});

  final int personId;
  final bool included;

  /// exact: paise · percent: hundredths of a percent (50% = 5000) ·
  /// shares: count · adjust: ± paise on top of an equal split.
  final int? value;
}

/// Splits [weights] proportionally over [total] paise so the parts add up
/// exactly (largest-remainder rounding; ties go to the earlier person).
List<int> apportion(int total, List<int> weights) {
  final sum = weights.fold(0, (a, w) => a + w);
  if (sum <= 0 || weights.isEmpty) return List.filled(weights.length, 0);
  final parts = <int>[];
  final rema = <(int, int)>[];
  var used = 0;
  for (var i = 0; i < weights.length; i++) {
    final exact = total * weights[i];
    final p = exact ~/ sum;
    parts.add(p);
    used += p;
    rema.add((exact % sum, i));
  }
  rema.sort((a, b) => b.$1 != a.$1 ? b.$1.compareTo(a.$1) : a.$2.compareTo(b.$2));
  for (var k = 0; k < total - used; k++) {
    parts[rema[k % rema.length].$2]++;
  }
  return parts;
}

/// What each person owes for a bill of [total].
///
/// Returns null with [error] set when the inputs don't add up.
({Map<int, int>? owed, String? error}) computeOwed(
  SplitMethod method,
  int total,
  List<SplitInput> inputs,
) {
  final people = inputs.where((i) => i.included).toList();
  if (total <= 0) return (owed: null, error: 'Enter the amount');
  if (people.isEmpty) return (owed: null, error: 'Pick who this is split between');
  switch (method) {
    case SplitMethod.equal:
      final parts = apportion(total, List.filled(people.length, 1));
      return (
        owed: {for (var i = 0; i < people.length; i++) people[i].personId: parts[i]},
        error: null,
      );
    case SplitMethod.exact:
      final sum = people.fold(0, (a, p) => a + (p.value ?? 0));
      if (sum != total) {
        final diff = total - sum;
        return (
          owed: null,
          error: diff > 0 ? '${_r(diff)} still to assign' : '${_r(-diff)} too much assigned',
        );
      }
      return (owed: {for (final p in people) p.personId: p.value ?? 0}, error: null);
    case SplitMethod.percent:
      final sum = people.fold(0, (a, p) => a + (p.value ?? 0));
      if (sum != 10000) {
        return (owed: null, error: 'Percentages add up to ${_pct(sum)}, not 100%');
      }
      final parts = apportion(total, [for (final p in people) p.value ?? 0]);
      return (
        owed: {for (var i = 0; i < people.length; i++) people[i].personId: parts[i]},
        error: null,
      );
    case SplitMethod.shares:
      final sum = people.fold(0, (a, p) => a + (p.value ?? 0));
      if (sum <= 0) return (owed: null, error: 'Give at least one share');
      final parts = apportion(total, [for (final p in people) p.value ?? 0]);
      return (
        owed: {for (var i = 0; i < people.length; i++) people[i].personId: parts[i]},
        error: null,
      );
    case SplitMethod.adjust:
      final adj = people.fold(0, (a, p) => a + (p.value ?? 0));
      final rest = total - adj;
      if (rest < 0) return (owed: null, error: 'Adjustments are more than the total');
      final parts = apportion(rest, List.filled(people.length, 1));
      final owed = <int, int>{};
      for (var i = 0; i < people.length; i++) {
        final v = parts[i] + (people[i].value ?? 0);
        if (v < 0) return (owed: null, error: 'An adjustment makes someone’s share negative');
        owed[people[i].personId] = v;
      }
      return (owed: owed, error: null);
  }
}

/// A suggested or recorded transfer: [from] pays [to].
class Transfer {
  const Transfer(this.from, this.to, this.amount);

  final int from;
  final int to;
  final int amount;

  @override
  String toString() => 'Transfer($from → $to: $amount)';
}

/// Who owes whom on one bill. Each debtor's shortfall is divided among the
/// people who overpaid, in proportion to how much they overpaid.
List<Transfer> billDebts(Map<int, int> paid, Map<int, int> owed) {
  final ids = {...paid.keys, ...owed.keys};
  final creditors = <int, int>{};
  final debtors = <int, int>{};
  for (final id in ids) {
    final net = (paid[id] ?? 0) - (owed[id] ?? 0);
    if (net > 0) creditors[id] = net;
    if (net < 0) debtors[id] = -net;
  }
  if (creditors.isEmpty || debtors.isEmpty) return const [];
  final credIds = creditors.keys.toList()..sort();
  final out = <Transfer>[];
  for (final d in debtors.keys.toList()..sort()) {
    final parts = apportion(debtors[d]!, [for (final c in credIds) creditors[c]!]);
    for (var i = 0; i < credIds.length; i++) {
      if (parts[i] > 0) out.add(Transfer(d, credIds[i], parts[i]));
    }
  }
  return out;
}

/// The fewest payments that settle everyone's [nets] (paid − owed).
List<Transfer> simplifyDebts(Map<int, int> nets) {
  final cred = [
    for (final e in nets.entries)
      if (e.value > 0) [e.key, e.value],
  ];
  final debt = [
    for (final e in nets.entries)
      if (e.value < 0) [e.key, -e.value],
  ];
  final out = <Transfer>[];
  while (cred.isNotEmpty && debt.isNotEmpty) {
    cred.sort((a, b) => b[1] != a[1] ? b[1].compareTo(a[1]) : a[0].compareTo(b[0]));
    debt.sort((a, b) => b[1] != a[1] ? b[1].compareTo(a[1]) : a[0].compareTo(b[0]));
    final c = cred.first;
    final d = debt.first;
    final x = c[1] < d[1] ? c[1] : d[1];
    out.add(Transfer(d[0], c[0], x));
    c[1] -= x;
    d[1] -= x;
    if (c[1] == 0) cred.removeAt(0);
    if (d[1] == 0) debt.removeAt(0);
  }
  return out;
}

String _r(int paise) {
  final r = paise ~/ 100;
  final p = paise % 100;
  return p == 0 ? '₹$r' : '₹$r.${p.toString().padLeft(2, '0')}';
}

String _pct(int hundredths) {
  final w = hundredths ~/ 100;
  final f = hundredths % 100;
  return f == 0 ? '$w%' : '$w.${f.toString().padLeft(2, '0')}%';
}
