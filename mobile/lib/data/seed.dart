import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/money/money.dart';
import 'backup.dart';
import 'ledger.dart';

/// On the very first launch, loads `assets/seed/seed.json` if the build has
/// one (it is git-ignored: personal data never goes into the repository).
/// Without it the app starts empty.
Future<void> seedIfFirstLaunch(Ledger ledger, Backup backup, {AssetBundle? bundle}) async {
  if (await ledger.pref('seeded') != null) return;
  final hasData = (await ledger.banks()).isNotEmpty || (await ledger.cards()).isNotEmpty;
  if (!hasData) {
    try {
      final json = await (bundle ?? rootBundle).loadString('assets/seed/seed.json');
      await backup.restore(json);
    } on FlutterError {
      // No seed file in this build.
    }
  }
  await ledger.setPref('seeded', DateTime.now().toIso8601String());
}

/// Bank balances from the bundled seed file, by account number (and by
/// name for accounts without one). Empty when the build has no seed.
Future<List<({String name, String accountNumber, int balance})>> seedBankBalances({
  AssetBundle? bundle,
}) async {
  try {
    final json = await (bundle ?? rootBundle).loadString('assets/seed/seed.json');
    final root = jsonDecode(json);
    if (root is! Map<String, Object?>) return const [];
    return [
      for (final b in (root['banks'] as List<Object?>?) ?? const <Object?>[])
        if (b is Map<String, Object?>)
          (
            name: '${b['name'] ?? ''}',
            accountNumber: '${b['accountNumber'] ?? ''}',
            balance: Money.tryParse('${b['balance'] ?? ''}', allowGrouping: true)?.paise ?? 0,
          ),
    ];
  } on FlutterError {
    return const [];
  }
}
