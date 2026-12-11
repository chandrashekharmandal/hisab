import 'dart:convert';

import 'package:drift/drift.dart';

import '../core/money/money.dart';
import 'card_secrets.dart';
import 'database.dart';
import 'ledger.dart';

/// JSON backup / restore. The same format seeds the app on first launch.
///
/// Money is written as decimal strings ("7221.26"). Card numbers and CVVs
/// are only written when [includeSecrets] is true.
class Backup {
  const Backup(this.ledger, this.secrets);

  final Ledger ledger;
  final CardSecrets secrets;

  static const format = 'hisab-backup';

  Future<String> export({bool includeSecrets = false}) async {
    final db = ledger.db;
    final cards = await db.select(db.creditCards).get();
    final cardJson = <Map<String, Object?>>[];
    for (final c in cards) {
      final s = includeSecrets ? await secrets.read(c.id) : const CardSecret();
      cardJson.add({
        'id': c.id,
        'name': c.name,
        'issuer': c.issuer,
        'network': c.network,
        'last4': c.last4,
        'limit': _m(c.creditLimit),
        'spent': _m(c.spent),
        'expiry': c.expiry,
        'dueDay': c.dueDay,
        'spentAsOf': c.spentAsOf,
        if (s.number != null) 'number': s.number,
        if (s.cvv != null) 'cvv': s.cvv,
      });
    }
    final data = {
      'format': format,
      'version': 1,
      'exportedAt': ledger.now.toIso8601String(),
      'banks': [
        for (final b in await db.select(db.banks).get())
          {
            'id': b.id,
            'name': b.name,
            'accountNumber': b.accountNumber,
            'ifsc': b.ifsc,
            'balance': _m(b.balance),
            'balanceAsOf': b.balanceAsOf,
          },
      ],
      'cards': cardJson,
      'funds': [
        for (final f in await db.select(db.funds).get())
          {
            'id': f.id,
            'name': f.name,
            'invested': _m(f.invested),
            'current': f.currentValue == null ? null : _m(f.currentValue!),
            'sip': _m(f.sip),
            'sipDay': f.sipDay,
            'lastSipMonth': f.lastSipMonth,
          },
      ],
      'stocks': [
        for (final s in await db.select(db.stocks).get())
          {
            'id': s.id,
            'name': s.name,
            'invested': _m(s.invested),
            'current': s.currentValue == null ? null : _m(s.currentValue!),
            'quantity': s.quantity,
          },
      ],
      'loans': [
        for (final l in await db.select(db.loans).get())
          {
            'id': l.id,
            'name': l.name,
            'lender': l.lender,
            'accountNumber': l.accountNumber,
            'type': l.type,
            'principal': _m(l.principal),
            'outstanding': _m(l.outstanding),
            'rateBps': l.rateBps,
            'tenureMonths': l.tenureMonths,
            'emi': _m(l.emi),
            'startDate': l.startDate,
            'emiDay': l.emiDay,
            'lastEmiMonth': l.lastEmiMonth,
            'closed': l.closed,
          },
      ],
      'entries': [
        for (final e in await db.select(db.entries).get())
          {
            'kind': e.kind,
            'amount': _m(e.amount),
            'fromType': e.fromType,
            'fromId': e.fromId,
            'toType': e.toType,
            'toId': e.toId,
            'category': e.category,
            'merchant': e.merchant,
            'note': e.note,
            'interest': e.interest == null ? null : _m(e.interest!),
            'at': e.at,
            'source': e.source,
            'applied': e.applied,
            'needsReview': e.needsReview,
          },
      ],
      'seenSms': [for (final s in await db.select(db.seenSms).get()) s.hash],
      // Monthly plans and the sectors you taught it for merchants.
      'plans': await ledger.prefsWithPrefix('plan.'),
      'categoryRules': ?await ledger.pref('categoryRules'),
      'split': {
        'people': [
          for (final p in await db.select(db.people).get())
            {
              'id': p.id,
              'name': p.name,
              'phone': p.phone,
              'note': p.note,
              'isMe': p.isMe,
              'archived': p.archived,
            },
        ],
        'groups': [
          for (final g in await db.select(db.splitGroups).get())
            {
              'id': g.id,
              'name': g.name,
              'kind': g.kind,
              'simplify': g.simplify,
              'archived': g.archived,
              'createdAt': g.createdAt,
            },
        ],
        'members': [
          for (final m in await db.select(db.groupMembers).get())
            {'groupId': m.groupId, 'personId': m.personId},
        ],
        'bills': [
          for (final b in await db.select(db.splitBills).get())
            {
              'id': b.id,
              'groupId': b.groupId,
              'kind': b.kind,
              'title': b.title,
              'amount': _m(b.amount),
              'category': b.category,
              'method': b.method,
              'at': b.at,
              'note': b.note,
              'dueAt': b.dueAt,
              'entryId': b.entryId,
            },
        ],
        'shares': [
          for (final x in await db.select(db.splitShares).get())
            {
              'billId': x.billId,
              'personId': x.personId,
              'paid': _m(x.paid),
              'owed': _m(x.owed),
              'input': x.input,
            },
        ],
      },
    };
    return const JsonEncoder.withIndent('  ').convert(data);
  }

  /// Replaces everything with the contents of [json]. Ids are kept so
  /// entries still point at the right accounts. Throws [FormatException].
  Future<RestoreSummary> restore(String json) async {
    final Object? decoded;
    try {
      decoded = jsonDecode(json);
    } on FormatException {
      throw const FormatException('This file is not valid JSON.');
    }
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('This is not a Hisab backup.');
    }
    final root = decoded;
    List<Map<String, Object?>> list(String key) => [
      for (final v in (root[key] as List<Object?>?) ?? const <Object?>[])
        if (v is Map<String, Object?>) v,
    ];
    final banks = list('banks');
    final cards = list('cards');
    final funds = list('funds');
    final stocks = list('stocks');
    final entries = list('entries');
    final loans = list('loans');
    if (banks.isEmpty && cards.isEmpty && funds.isEmpty && stocks.isEmpty && loans.isEmpty) {
      throw const FormatException('The file has no accounts, cards or investments.');
    }
    final db = ledger.db;
    final nowMs = ledger.now.millisecondsSinceEpoch;
    final oldCards = await db.select(db.creditCards).get();
    final secretsToWrite = <int, CardSecret>{};

    await db.transaction(() async {
      for (final t in db.allTables) {
        if (t is Prefs) continue;
        await db.delete(t).go();
      }
      var i = 0;
      for (final b in banks) {
        await db
            .into(db.banks)
            .insert(
              BanksCompanion.insert(
                id: _id(b),
                name: _s(b, 'name'),
                accountNumber: Value(_s(b, 'accountNumber')),
                ifsc: Value(_sn(b, 'ifsc')),
                balance: Value(_p(b['balance'])),
                balanceAsOf: _i(b['balanceAsOf']) ?? nowMs,
                sortOrder: Value(i++),
              ),
            );
      }
      i = 0;
      for (final c in cards) {
        final number = _sn(c, 'number')?.replaceAll(RegExp(r'\s'), '');
        final last4 =
            _sn(c, 'last4') ??
            (number != null && number.length >= 4 ? number.substring(number.length - 4) : '');
        final id = await db
            .into(db.creditCards)
            .insert(
              CreditCardsCompanion.insert(
                id: _id(c),
                name: _s(c, 'name'),
                issuer: Value(_s(c, 'issuer')),
                network: Value(_sn(c, 'network') ?? detectNetwork(number ?? '')),
                last4: Value(last4),
                creditLimit: Value(_p(c['limit'])),
                spent: Value(_p(c['spent'])),
                expiry: Value(_s(c, 'expiry')),
                dueDay: Value(_i(c['dueDay'])),
                spentAsOf: _i(c['spentAsOf']) ?? nowMs,
                sortOrder: Value(i++),
              ),
            );
        final secret = CardSecret(number: number, cvv: _sn(c, 'cvv'));
        if (!secret.isEmpty) secretsToWrite[id] = secret;
      }
      i = 0;
      for (final f in funds) {
        await db
            .into(db.funds)
            .insert(
              FundsCompanion.insert(
                id: _id(f),
                name: _s(f, 'name'),
                invested: Value(_p(f['invested'])),
                currentValue: Value(f['current'] == null ? null : _p(f['current'])),
                sip: Value(_p(f['sip'])),
                sipDay: Value(_i(f['sipDay'])),
                lastSipMonth: Value(_sn(f, 'lastSipMonth')),
                sortOrder: Value(i++),
              ),
            );
      }
      i = 0;
      for (final s in stocks) {
        await db
            .into(db.stocks)
            .insert(
              StocksCompanion.insert(
                id: _id(s),
                name: _s(s, 'name'),
                invested: Value(_p(s['invested'])),
                currentValue: Value(s['current'] == null ? null : _p(s['current'])),
                quantity: Value(_i(s['quantity'])),
                sortOrder: Value(i++),
              ),
            );
      }
      i = 0;
      for (final l in loans) {
        await db
            .into(db.loans)
            .insert(
              LoansCompanion.insert(
                id: _id(l),
                name: _s(l, 'name'),
                lender: Value(_s(l, 'lender')),
                accountNumber: Value(_s(l, 'accountNumber')),
                type: Value(_sn(l, 'type') ?? 'personal'),
                principal: _p(l['principal']),
                outstanding: _p(l['outstanding']),
                rateBps: _i(l['rateBps']) ?? 0,
                tenureMonths: _i(l['tenureMonths']) ?? 0,
                emi: _p(l['emi']),
                startDate: _i(l['startDate']) ?? nowMs,
                emiDay: Value(_i(l['emiDay'])),
                lastEmiMonth: Value(_sn(l, 'lastEmiMonth')),
                closed: Value(l['closed'] == true),
                sortOrder: Value(i++),
              ),
            );
      }
      for (final e in entries) {
        final amount = _p(e['amount']);
        if (amount <= 0) continue;
        await db
            .into(db.entries)
            .insert(
              EntriesCompanion.insert(
                kind: EntryKind.fromId(_sn(e, 'kind')).id,
                amount: amount,
                fromType: Value(_sn(e, 'fromType')),
                fromId: Value(_i(e['fromId'])),
                toType: Value(_sn(e, 'toType')),
                toId: Value(_i(e['toId'])),
                category: _sn(e, 'category') ?? 'other',
                merchant: Value(_sn(e, 'merchant')),
                note: Value(_sn(e, 'note')),
                interest: Value(e['interest'] == null ? null : _p(e['interest'])),
                at: _i(e['at']) ?? nowMs,
                source: Value(_sn(e, 'source') ?? 'manual'),
                // Balances in the file already include these entries.
                applied: Value(e['applied'] != false),
                needsReview: Value(e['needsReview'] == true),
              ),
            );
      }
      await _restoreSplit(root['split'], nowMs);
      for (final h in (root['seenSms'] as List<Object?>?) ?? const <Object?>[]) {
        if (h is String) {
          await db
              .into(db.seenSms)
              .insert(
                SeenSmsCompanion.insert(hash: h, at: nowMs),
                mode: InsertMode.insertOrIgnore,
              );
        }
      }
      // Older files have no plans; keep the ones on the phone then.
      final plans = root['plans'];
      if (plans is Map) {
        for (final e in plans.entries) {
          final k = '${e.key}';
          final v = e.value;
          if (k.startsWith('plan.') && v is String) await ledger.setPref(k, v);
        }
      }
      final rules = root['categoryRules'];
      if (rules is String) await ledger.setPref('categoryRules', rules);
    });

    // Secrets of cards that no longer exist are removed; others replaced
    // only when the file carries them.
    for (final c in oldCards) {
      if (!secretsToWrite.containsKey(c.id) && !cards.any((x) => _i(x['id']) == c.id)) {
        await secrets.delete(c.id);
      }
    }
    for (final e in secretsToWrite.entries) {
      await secrets.write(e.key, e.value);
    }
    return RestoreSummary(
      banks: banks.length,
      cards: cards.length,
      funds: funds.length,
      stocks: stocks.length,
      entries: entries.length,
      cardSecrets: secretsToWrite.length,
      loans: loans.length,
    );
  }

  /// Reads only card numbers and CVVs from a backup and saves them for the
  /// matching cards (by last 4 digits, else by name). Nothing else changes.
  /// Returns how many cards were updated.
  Future<int> importCardSecrets(String json) async {
    final Object? decoded;
    try {
      decoded = jsonDecode(json);
    } on FormatException {
      throw const FormatException('This file is not valid JSON.');
    }
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('This is not a Hisab backup.');
    }
    final items = [
      for (final v in (decoded['cards'] as List<Object?>?) ?? const <Object?>[])
        if (v is Map<String, Object?>) v,
    ];
    final cards = await ledger.cards();
    var updated = 0;
    for (final item in items) {
      final number = _sn(item, 'number')?.replaceAll(RegExp(r'\s'), '');
      final cvv = _sn(item, 'cvv');
      if ((number ?? '').isEmpty && (cvv ?? '').isEmpty) continue;
      final last4 =
          _sn(item, 'last4') ??
          (number != null && number.length >= 4 ? number.substring(number.length - 4) : null);
      final name = _sn(item, 'name')?.toLowerCase();
      CreditCard? match;
      for (final c in cards) {
        if (last4 != null && c.last4 == last4) match = c;
      }
      match ??= cards.where((c) => c.name.toLowerCase() == name).firstOrNull;
      if (match == null) continue;
      final old = await secrets.read(match.id);
      await secrets.write(match.id, CardSecret(number: number ?? old.number, cvv: cvv ?? old.cvv));
      updated++;
    }
    if (updated == 0) {
      throw const FormatException('No card numbers in this file matched your saved cards.');
    }
    return updated;
  }

  Future<void> _restoreSplit(Object? raw, int nowMs) async {
    final db = ledger.db;
    List<Map<String, Object?>> rows(String key) => [
      if (raw is Map<String, Object?>)
        for (final v in (raw[key] as List<Object?>?) ?? const <Object?>[])
          if (v is Map<String, Object?>) v,
    ];
    final people = rows('people');
    for (final p in people) {
      await db
          .into(db.people)
          .insert(
            PeopleCompanion.insert(
              id: _id(p),
              name: _s(p, 'name'),
              phone: Value(_s(p, 'phone')),
              note: Value(_sn(p, 'note')),
              isMe: Value(p['isMe'] == true),
              archived: Value(p['archived'] == true),
            ),
          );
    }
    if (!people.any((p) => p['isMe'] == true)) {
      await db.into(db.people).insert(PeopleCompanion.insert(name: 'You', isMe: const Value(true)));
    }
    for (final g in rows('groups')) {
      await db
          .into(db.splitGroups)
          .insert(
            SplitGroupsCompanion.insert(
              id: _id(g),
              name: _s(g, 'name'),
              kind: Value(_sn(g, 'kind') ?? 'other'),
              simplify: Value(g['simplify'] != false),
              archived: Value(g['archived'] == true),
              createdAt: _i(g['createdAt']) ?? nowMs,
            ),
          );
    }
    for (final m in rows('members')) {
      final g = _i(m['groupId']);
      final p = _i(m['personId']);
      if (g == null || p == null) continue;
      await db
          .into(db.groupMembers)
          .insert(
            GroupMembersCompanion.insert(groupId: g, personId: p),
            mode: InsertMode.insertOrIgnore,
          );
    }
    for (final b in rows('bills')) {
      await db
          .into(db.splitBills)
          .insert(
            SplitBillsCompanion.insert(
              id: _id(b),
              groupId: Value(_i(b['groupId'])),
              kind: _sn(b, 'kind') ?? 'expense',
              title: _s(b, 'title'),
              amount: _p(b['amount']),
              category: Value(_sn(b, 'category') ?? 'other'),
              method: Value(_sn(b, 'method') ?? 'equal'),
              at: _i(b['at']) ?? nowMs,
              note: Value(_sn(b, 'note')),
              dueAt: Value(_i(b['dueAt'])),
              entryId: Value(_i(b['entryId'])),
            ),
          );
    }
    for (final x in rows('shares')) {
      final b = _i(x['billId']);
      final p = _i(x['personId']);
      if (b == null || p == null) continue;
      await db
          .into(db.splitShares)
          .insert(
            SplitSharesCompanion.insert(
              billId: b,
              personId: p,
              paid: Value(_p(x['paid'])),
              owed: Value(_p(x['owed'])),
              input: Value(_i(x['input'])),
            ),
            mode: InsertMode.insertOrIgnore,
          );
    }
  }

  static String _m(int paise) => Money(paise).toApi();

  static int _p(Object? v) {
    if (v == null) return 0;
    if (v is int) return v * 100;
    return Money.tryParse(v.toString(), allowGrouping: true)?.paise ?? 0;
  }

  static int? _i(Object? v) => v is int ? v : (v is num ? v.toInt() : int.tryParse('${v ?? ''}'));

  static Value<int> _id(Map<String, Object?> m) {
    final id = _i(m['id']);
    return id == null ? const Value.absent() : Value(id);
  }

  static String _s(Map<String, Object?> m, String k) => _sn(m, k) ?? '';

  static String? _sn(Map<String, Object?> m, String k) {
    final v = m[k];
    if (v == null) return null;
    final s = v.toString().trim();
    return s.isEmpty ? null : s;
  }
}

class RestoreSummary {
  const RestoreSummary({
    required this.banks,
    required this.cards,
    required this.funds,
    required this.stocks,
    required this.entries,
    required this.cardSecrets,
    this.loans = 0,
  });

  final int banks;
  final int cards;
  final int funds;
  final int stocks;
  final int entries;
  final int cardSecrets;
  final int loans;

  @override
  String toString() {
    final parts = [
      '$banks banks',
      '$cards cards',
      '$funds funds',
      '$stocks stocks',
      if (loans > 0) '$loans loans',
      if (entries > 0) '$entries entries',
      if (cardSecrets > 0) '$cardSecrets card numbers',
    ];
    return 'Restored ${parts.join(', ')}.';
  }
}
