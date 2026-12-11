import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

/// A calendar month, sent to the API as `YYYY-MM`.
@immutable
class YearMonth implements Comparable<YearMonth> {
  const YearMonth(this.year, this.month) : assert(month >= 1 && month <= 12);

  factory YearMonth.of(DateTime d) => YearMonth(d.year, d.month);

  factory YearMonth.now() => YearMonth.of(DateTime.now());

  static YearMonth? tryParse(String? s) {
    if (s == null) return null;
    final m = RegExp(r'^(\d{4})-(\d{2})').firstMatch(s);
    if (m == null) return null;
    final month = int.parse(m.group(2)!);
    if (month < 1 || month > 12) return null;
    return YearMonth(int.parse(m.group(1)!), month);
  }

  final int year;
  final int month;

  YearMonth get previous => month == 1 ? YearMonth(year - 1, 12) : YearMonth(year, month - 1);
  YearMonth get next => month == 12 ? YearMonth(year + 1, 1) : YearMonth(year, month + 1);

  DateTime get firstDay => DateTime(year, month);
  DateTime get lastDay => DateTime(year, month + 1, 0);

  String toApi() => '$year-${month.toString().padLeft(2, '0')}';

  String get label => DateFormat('MMMM yyyy').format(firstDay);
  String get shortLabel => DateFormat('MMM').format(firstDay);

  @override
  int compareTo(YearMonth other) =>
      year != other.year ? year.compareTo(other.year) : month.compareTo(other.month);

  @override
  bool operator ==(Object other) =>
      other is YearMonth && other.year == year && other.month == month;

  @override
  int get hashCode => Object.hash(year, month);

  @override
  String toString() => toApi();
}

/// `YYYY-MM-DD` for a calendar date (no time zone conversion).
String formatApiDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime? parseApiDate(String? s) {
  if (s == null) return null;
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(s);
  if (m == null) return null;
  return DateTime(int.parse(m.group(1)!), int.parse(m.group(2)!), int.parse(m.group(3)!));
}

/// ISO-8601 instant with the device's current UTC offset:
/// `2026-11-08T14:30:00+05:30`.
String formatApiInstant(DateTime local) {
  final d = local.toLocal();
  final offset = d.timeZoneOffset;
  final sign = offset.isNegative ? '-' : '+';
  final abs = offset.abs();
  final hh = abs.inHours.toString().padLeft(2, '0');
  final mm = (abs.inMinutes % 60).toString().padLeft(2, '0');
  String two(int v) => v.toString().padLeft(2, '0');
  return '${formatApiDate(d)}T${two(d.hour)}:${two(d.minute)}:${two(d.second)}$sign$hh:$mm';
}

/// The wall-clock time written in an API instant, in the user's time zone as
/// the server rendered it. `2026-11-08T14:30:00+05:30` → 2026-11-08 14:30
/// (a naive local [DateTime]), independent of the device's own time zone.
DateTime parseWallClock(String iso) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})(?:[T ](\d{2}):(\d{2})(?::(\d{2}))?)?')
      .firstMatch(iso);
  if (m == null) return DateTime.parse(iso).toLocal();
  int g(int i) => int.parse(m.group(i) ?? '0');
  return DateTime(g(1), g(2), g(3), g(4), g(5), g(6));
}

final DateFormat _dayHeader = DateFormat('EEE, d MMM yyyy');
final DateFormat _shortDate = DateFormat('d MMM yyyy');
final DateFormat _dayMonth = DateFormat('d MMM');
final DateFormat _time = DateFormat('h:mm a');

String formatDayHeader(DateTime d, {DateTime? today}) {
  final now = today ?? DateTime.now();
  final t = DateTime(now.year, now.month, now.day);
  final day = DateTime(d.year, d.month, d.day);
  if (day == t) return 'Today';
  if (day == t.subtract(const Duration(days: 1))) return 'Yesterday';
  return _dayHeader.format(d);
}

String formatShortDate(DateTime d) => _shortDate.format(d);
String formatDayMonth(DateTime d) => _dayMonth.format(d);
String formatTime(DateTime d) => _time.format(d);
