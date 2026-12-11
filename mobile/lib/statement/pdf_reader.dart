import 'package:flutter/foundation.dart';
import 'package:pdfrx/pdfrx.dart';

import '../data/card_secrets.dart';

/// The PDF needs a password, or the one given was wrong.
class PdfPasswordNeeded implements Exception {
  const PdfPasswordNeeded({required this.triedSaved});

  /// The saved statement password was tried and didn't open it.
  final bool triedSaved;
}

/// Statement PDFs share one password (banks use the same one every month),
/// kept in the Android keystore like card numbers. Never in the database or
/// backups.
class StatementPassword {
  const StatementPassword(this._store);

  final SecretStore _store;
  static const _key = 'statement.pdfPassword';

  Future<String?> read() => _store.read(_key);
  Future<void> save(String password) => _store.write(_key, password);
  Future<void> clear() => _store.delete(_key);
}

/// The text of every page, line by line, in reading order. Everything
/// happens on the phone.
Future<List<String>> readPdfLines(Uint8List bytes, {String? password}) async {
  await pdfrxFlutterInitialize();
  final PdfDocument doc;
  try {
    doc = await PdfDocument.openData(
      bytes,
      passwordProvider: password == null ? null : () => password,
      firstAttemptByEmptyPassword: password == null,
    );
  } on PdfPasswordException {
    throw PdfPasswordNeeded(triedSaved: password != null);
  }
  try {
    final lines = <String>[];
    for (final page in doc.pages) {
      final text = await page.loadStructuredText(ensureLoaded: true);
      lines.addAll(text.fullText.split(RegExp(r'\r?\n')));
    }
    return lines;
  } finally {
    await doc.dispose();
  }
}
