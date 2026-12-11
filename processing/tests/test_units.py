from __future__ import annotations

from datetime import date
from decimal import Decimal

import pytest

from app.parsers.amounts import parse_amount, parse_indicator
from app.parsers.dates import match_leading_date, parse_date


@pytest.mark.parametrize(
    ("raw", "value", "sign", "marker"),
    [
        ("1,20,000.50", "120000.50", None, None),
        ("1,200.00 Dr", "1200.00", None, "DR"),
        ("450.00 CR", "450.00", None, "CR"),
        ("450.00Cr", "450.00", None, "CR"),
        ("(450.00)", "450.00", "-", None),
        ("-450.00", "450.00", "-", None),
        ("450.00-", "450.00", "-", None),
        ("+450.00", "450.00", "+", None),
        ("₹ 450", "450.00", None, None),
        ("₹450.5", "450.50", None, None),
        ("INR 450", "450.00", None, None),
        ("Rs. 1,234.56", "1234.56", None, None),
        ("-₹ 450.00", "450.00", "-", None),
        ("  12,34,56,789.01  ", "123456789.01", None, None),
        ("0.10", "0.10", None, None),
    ],
)
def test_parse_amount_shapes(raw: str, value: str, sign: str | None, marker: str | None) -> None:
    amt = parse_amount(raw)
    assert amt is not None
    assert isinstance(amt.value, Decimal)
    assert amt.value == Decimal(value)
    assert str(amt.value) == value
    assert amt.sign == sign
    assert amt.marker == marker


@pytest.mark.parametrize("raw", ["", "  ", "-", "NA", "abc", "12/10/2026", "1.2.3", None, "Dr"])
def test_parse_amount_rejects_non_amounts(raw: object) -> None:
    assert parse_amount(raw) is None


def test_amount_beyond_float_precision_is_exact() -> None:
    # A float would round this to 12345678901234568.0
    amt = parse_amount("1,23,45,67,89,01,23,45,67.89")
    assert amt is not None
    assert str(amt.value) == "12345678901234567.89"


def test_decimal_sums_are_exact() -> None:
    a, b = parse_amount("0.10"), parse_amount("0.20")
    assert a is not None and b is not None
    assert a.value + b.value == Decimal("0.30")
    assert 0.1 + 0.2 != 0.3  # the float trap we avoid


def test_xlsx_float_cell_converted_via_repr() -> None:
    amt = parse_amount(450.1)
    assert amt is not None and str(amt.value) == "450.10"


@pytest.mark.parametrize(
    ("raw", "expected"),
    [
        ("02/10/26", date(2026, 10, 2)),
        ("02/10/2026", date(2026, 10, 2)),
        ("02-10-2026", date(2026, 10, 2)),
        ("02-10-26", date(2026, 10, 2)),
        ("02-Oct-26", date(2026, 10, 2)),
        ("02-Oct-2026", date(2026, 10, 2)),
        ("02 Oct 2026", date(2026, 10, 2)),
        ("2 Sept 2026", date(2026, 9, 2)),
        ("2026-10-02", date(2026, 10, 2)),
        ("02.10.2026", date(2026, 10, 2)),
        ("03/04/2026", date(2026, 4, 3)),  # day-first, never month-first
        ("13/01/2026", date(2026, 1, 13)),
        ("02/10/2026 14:22:05", date(2026, 10, 2)),
        ("2026-10-02 00:00:00", date(2026, 10, 2)),
    ],
)
def test_parse_date_formats(raw: str, expected: date) -> None:
    assert parse_date(raw) == expected


@pytest.mark.parametrize("raw", ["01/13/2026", "2026-02-30", "Date", "Opening Balance", "02/10/2026 foo", "", "450.00"])
def test_parse_date_rejects(raw: str) -> None:
    assert parse_date(raw) is None


def test_match_leading_date() -> None:
    assert match_leading_date("02 Oct 2026 AMAZON 1,234.00") == (date(2026, 10, 2), "AMAZON 1,234.00")
    assert match_leading_date("Statement 02/10/2026") is None


def test_parse_indicator() -> None:
    assert parse_indicator("Dr") == "DR"
    assert parse_indicator("CR.") == "CR"
    assert parse_indicator("Debit") == "DR"
    assert parse_indicator("UPI") is None
