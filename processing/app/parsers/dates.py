"""Day-first date parsing for Indian statements. Month-first is never attempted."""

from __future__ import annotations

import re
from datetime import date, datetime

_MONTHS = {
    "jan": 1, "feb": 2, "mar": 3, "apr": 4, "may": 5, "jun": 6,
    "jul": 7, "aug": 8, "sep": 9, "oct": 10, "nov": 11, "dec": 12,
}
_FULL_MONTHS = {
    "january", "february", "march", "april", "may", "june", "july", "august",
    "september", "sept", "october", "november", "december",
}

# Order matters: ISO (4-digit year first) before numeric day-first.
_ISO = re.compile(r"(\d{4})[-/](\d{1,2})[-/](\d{1,2})")
_NUMERIC = re.compile(r"(\d{1,2})([/\-.])(\d{1,2})\2(\d{4}|\d{2})(?!\d)")
_NAMED = re.compile(r"(\d{1,2})[\s\-/]*([A-Za-z]{3,9})\.?[\s\-/,']*(\d{4}|\d{2})(?!\d)")

# What may follow a date inside a single cell (e.g. a time component).
_CELL_TAIL = re.compile(r"^(?:[\sT]+\d{1,2}:\d{2}(?::\d{2})?(?:\.\d+)?\s*(?:[AaPp][Mm])?)?\s*$")


def _year(y: str) -> int:
    n = int(y)
    if len(y) == 2:
        n += 2000 if n < 70 else 1900
    return n


def _build(day: int, month: int, year: int) -> date | None:
    try:
        return date(year, month, day)
    except ValueError:
        return None


def _match_at_start(s: str) -> tuple[date, int] | None:
    """Match a date at the start of ``s``; returns (date, end index)."""
    m = _ISO.match(s)
    if m:
        d = _build(int(m.group(3)), int(m.group(2)), int(m.group(1)))
        return (d, m.end()) if d else None
    m = _NUMERIC.match(s)
    if m:
        d = _build(int(m.group(1)), int(m.group(3)), _year(m.group(4)))
        return (d, m.end()) if d else None
    m = _NAMED.match(s)
    if m:
        name = m.group(2).lower()
        if len(name) > 3 and name not in _FULL_MONTHS:
            return None
        month = _MONTHS.get(name[:3])
        if month is None:
            return None
        d = _build(int(m.group(1)), month, _year(m.group(3)))
        return (d, m.end()) if d else None
    return None


def parse_date(value: object) -> date | None:
    """Parse a whole cell as a date. Accepts date/datetime objects (XLSX)."""
    if isinstance(value, datetime):
        return value.date()
    if isinstance(value, date):
        return value
    if not isinstance(value, str):
        return None
    s = value.strip()
    if not s:
        return None
    hit = _match_at_start(s)
    if hit is None:
        return None
    d, end = hit
    return d if _CELL_TAIL.match(s[end:]) else None


def match_leading_date(line: str) -> tuple[date, str] | None:
    """For text lines: a date at the very start, followed by whitespace. Returns (date, rest)."""
    s = line.lstrip()
    hit = _match_at_start(s)
    if hit is None:
        return None
    d, end = hit
    rest = s[end:]
    if rest and not rest[0].isspace():
        return None
    return d, rest.strip()
