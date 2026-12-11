import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Full card number and CVV, kept in the Android Keystore / iOS Keychain
/// (never in the SQLite database, never in backups unless you ask).
class CardSecret {
  const CardSecret({this.number, this.cvv});

  final String? number;
  final String? cvv;

  bool get isEmpty => (number ?? '').isEmpty && (cvv ?? '').isEmpty;
}

abstract interface class SecretStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class KeystoreSecretStore implements SecretStore {
  const KeystoreSecretStore([this._storage = const FlutterSecureStorage()]);

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) => _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

class MemorySecretStore implements SecretStore {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

class CardSecrets {
  const CardSecrets(this._store);

  final SecretStore _store;

  Future<CardSecret> read(int cardId) async => CardSecret(
    number: await _store.read('card.$cardId.number'),
    cvv: await _store.read('card.$cardId.cvv'),
  );

  Future<void> write(int cardId, CardSecret s) async {
    Future<void> put(String key, String? v) =>
        v == null || v.isEmpty ? _store.delete(key) : _store.write(key, v);
    await put('card.$cardId.number', s.number?.replaceAll(RegExp(r'\s'), ''));
    await put('card.$cardId.cvv', s.cvv);
  }

  Future<void> delete(int cardId) async {
    await _store.delete('card.$cardId.number');
    await _store.delete('card.$cardId.cvv');
  }
}

/// Card network from the number's prefix (IIN ranges).
String detectNetwork(String number) {
  final n = number.replaceAll(RegExp(r'\D'), '');
  if (n.isEmpty) return 'other';
  int p(int len) => n.length >= len ? int.parse(n.substring(0, len)) : -1;
  if (n.startsWith('4')) return 'visa';
  if (p(2) == 34 || p(2) == 37) return 'amex';
  if ((p(2) >= 51 && p(2) <= 55) || (p(4) >= 2221 && p(4) <= 2720)) return 'mastercard';
  // RuPay-JCB co-branded cards (e.g. 3561…) are issued in India as RuPay.
  if (p(3) == 353 || p(3) == 356) return 'rupay';
  if (p(4) >= 3528 && p(4) <= 3589) return 'jcb';
  if (p(2) == 36 || p(2) == 38 || (p(3) >= 300 && p(3) <= 305)) return 'diners';
  if (p(2) == 60 || p(2) == 65 || p(2) == 81 || p(2) == 82 || p(3) == 508) return 'rupay';
  return 'other';
}

/// `5555 5555 5555 4444`; Amex as `3782 822463 10005`.
String formatCardNumber(String number) {
  final n = number.replaceAll(RegExp(r'\D'), '');
  if (n.length == 15) {
    return '${n.substring(0, 4)} ${n.substring(4, 10)} ${n.substring(10)}';
  }
  final parts = <String>[];
  for (var i = 0; i < n.length; i += 4) {
    parts.add(n.substring(i, i + 4 > n.length ? n.length : i + 4));
  }
  return parts.join(' ');
}
