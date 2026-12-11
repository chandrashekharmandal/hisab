"""Money parsing. Everything is ``decimal.Decimal`` -- floats are never used for arithmetic.

Accepted shapes include ``1,20,000.50``, ``1,200.00 Dr``, ``450.00 CR``, ``(450.00)``,
``-450.00``, ``450.00-``, ``+450.00``, ``₹ 450``, ``INR 450``, ``Rs. 450``.
"""

from __future__ import annotations

import re
from dataclasses import dataclass
from decimal import ROUND_HALF_UP, Decimal, InvalidOperation
from typing import Literal

Marker = Literal["DR", "CR"]

CENT = Decimal("0.01")

_CURRENCY_RE = re.compile(r"(?:₹|\bINR\b|\bRs\b\.?)", re.IGNORECASE)
_MARKER_SUFFIX_RE = re.compile(r"\s*(?<![a-z])(dr|cr|db|debit|credit)\.?\s*$", re.IGNORECASE)
_MARKER_PREFIX_RE = re.compile(r"^\s*(dr|cr)\.?\s+", re.IGNORECASE)
_NUMBER_RE = re.compile(r"^(?:\d+(?:\.\d+)?|\.\d+)$")
_EMPTY_TOKENS = {"", "-", "--", "na", "n/a", "nil", "null", "none"}


@dataclass(frozen=True)
class Amount:
    value: Decimal  # absolute value, quantized to 2 places
    sign: Literal["-", "+"] | None  # explicit sign / parentheses seen
    marker: Marker | None  # Dr/Cr suffix or prefix seen

    @property
    def signed(self) -> Decimal:
        """Value with sign applied (Dr marker or '-' => negative)."""
        negative = self.marker == "DR" or (self.marker is None and self.sign == "-")
        return -self.value if negative else self.value


def _to_decimal(value: object) -> Decimal | None:
    if isinstance(value, bool):
        return None
    if isinstance(value, Decimal):
        return value
    if isinstance(value, int):
        return Decimal(value)
    if isinstance(value, float):
        # Only reachable for XLSX numeric cells: the file format stores IEEE doubles and
        # openpyxl hands us a float. repr() is the shortest round-trip string, so
        # 450.1 -> Decimal("450.1") exactly; no float arithmetic ever happens.
        if value != value or value in (float("inf"), float("-inf")):
            return None
        return Decimal(repr(value))
    return None


def parse_amount(value: object) -> Amount | None:
    """Parse a money cell/token. Returns None for blanks and anything non-numeric."""
    if value is None:
        return None
    num = _to_decimal(value)
    if num is not None:
        sign: Literal["-", "+"] | None = "-" if num < 0 else None
        return Amount(abs(num).quantize(CENT, rounding=ROUND_HALF_UP), sign, None)

    if not isinstance(value, str):
        return None
    s = value.strip().replace(" ", " ")
    if s.lower() in _EMPTY_TOKENS:
        return None

    marker: Marker | None = None
    m = _MARKER_SUFFIX_RE.search(s)
    if m:
        marker = "CR" if m.group(1).lower() in ("cr", "credit") else "DR"
        s = s[: m.start()]
    else:
        m = _MARKER_PREFIX_RE.match(s)
        if m:
            marker = "CR" if m.group(1).lower() == "cr" else "DR"
            s = s[m.end():]

    s = _CURRENCY_RE.sub("", s).strip()
    sign = None
    if s.startswith("(") and s.endswith(")"):
        sign, s = "-", s[1:-1].strip()
    s = _CURRENCY_RE.sub("", s).strip()
    if s.startswith(("-", "+")):
        sign, s = ("-" if s[0] == "-" else "+"), s[1:].strip()
    elif s.endswith("-"):
        sign, s = "-", s[:-1].strip()
    s = _CURRENCY_RE.sub("", s).strip()

    s = s.replace(",", "").replace(" ", "")
    if not _NUMBER_RE.match(s):
        return None
    try:
        num = Decimal(s)
    except InvalidOperation:  # pragma: no cover - regex already guards
        return None
    return Amount(num.quantize(CENT, rounding=ROUND_HALF_UP), sign, marker)


def parse_indicator(value: object) -> Marker | None:
    """Interpret a separate Dr/Cr / Type column."""
    if not isinstance(value, str):
        return None
    v = re.sub(r"[^a-z]", "", value.lower())
    if v in {"dr", "d", "db", "debit", "withdrawal", "w", "wdl", "dbt"}:
        return "DR"
    if v in {"cr", "c", "credit", "deposit", "dep", "crd"}:
        return "CR"
    return None
