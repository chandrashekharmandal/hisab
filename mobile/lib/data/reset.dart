import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'backup.dart';
import 'ledger.dart';

const _undoFile = 'before-start-over.json';

Future<File> _file() async => File('${(await getApplicationDocumentsDirectory()).path}/$_undoFile');

/// Replaces everything with the starting data in `assets/seed/seed.json`,
/// after saving the current state to app-private storage (see
/// [undoStartOver]). Card numbers/CVVs in the keystore are kept. Returns
/// false when the build has no seed file.
Future<bool> startOver(Ledger ledger, Backup backup, {AssetBundle? bundle}) async {
  final String seed;
  try {
    seed = await (bundle ?? rootBundle).loadString('assets/seed/seed.json');
  } on FlutterError {
    return false;
  }
  await (await _file()).writeAsString(await backup.export(), flush: true);
  await backup.restore(seed);
  await _resetPrefs(ledger);
  return true;
}

Future<bool> canUndoStartOver() async {
  try {
    return await (await _file()).exists();
  } on Object {
    return false;
  }
}

/// Puts back what was there before the last [startOver].
Future<bool> undoStartOver(Ledger ledger, Backup backup) async {
  final f = await _file();
  if (!await f.exists()) return false;
  await backup.restore(await f.readAsString());
  await _resetPrefs(ledger);
  await f.delete();
  return true;
}

Future<void> _resetPrefs(Ledger ledger) async {
  // Remembered entry ids are meaningless after replacing the entries.
  await ledger.setPref('notDuplicates', '');
  await ledger.setPref('lastSeenAuto', '0');
}
