import '../money/money.dart';

typedef JsonMap = Map<String, Object?>;

/// Typed accessors for decoded JSON objects (the analyzer runs with
/// `strict-casts`, so every read is explicit).
extension JsonRead on JsonMap {
  String str(String key) {
    final v = this[key];
    if (v is String) return v;
    if (v == null) throw FormatException('Missing "$key"');
    return v.toString();
  }

  String? strOrNull(String key) {
    final v = this[key];
    if (v == null) return null;
    return v is String ? v : v.toString();
  }

  int? intOrNull(String key) {
    final v = this[key];
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v);
    return null;
  }

  int intOr(String key, int fallback) => intOrNull(key) ?? fallback;

  bool boolOr(String key, bool fallback) {
    final v = this[key];
    return v is bool ? v : fallback;
  }

  bool? boolOrNull(String key) {
    final v = this[key];
    return v is bool ? v : null;
  }

  Money money(String key) {
    final m = Money.fromJson(this[key]);
    if (m == null) throw FormatException('Missing money "$key"');
    return m;
  }

  Money? moneyOrNull(String key) => Money.fromJson(this[key]);

  Percent? percentOrNull(String key) => Percent.fromJson(this[key]);

  JsonMap? mapOrNull(String key) {
    final v = this[key];
    return v is Map ? v.cast<String, Object?>() : null;
  }

  List<JsonMap> mapList(String key) => asMapList(this[key]);
}

List<JsonMap> asMapList(Object? value) {
  if (value is! List) return const [];
  return [
    for (final e in value)
      if (e is Map) e.cast<String, Object?>(),
  ];
}

JsonMap asMap(Object? value) {
  if (value is Map) return value.cast<String, Object?>();
  throw const FormatException('Expected a JSON object');
}

/// Spring-style page: `{content, page, size, totalElements, totalPages}`.
class PageResult<T> {
  const PageResult({
    required this.content,
    required this.page,
    required this.size,
    required this.totalElements,
    required this.totalPages,
  });

  factory PageResult.fromJson(Object? json, T Function(JsonMap) item) {
    final m = asMap(json);
    return PageResult(
      content: m.mapList('content').map(item).toList(),
      page: m.intOr('page', 0),
      size: m.intOr('size', 20),
      totalElements: m.intOr('totalElements', 0),
      totalPages: m.intOr('totalPages', 0),
    );
  }

  final List<T> content;
  final int page;
  final int size;
  final int totalElements;
  final int totalPages;

  bool get hasMore => page + 1 < totalPages;
}
