"""Plain data types shared by all parsers."""

from __future__ import annotations

from dataclasses import dataclass, field
from datetime import date
from decimal import Decimal
from typing import Literal

Direction = Literal["DEBIT", "CREDIT"]


@dataclass
class RawRow:
    """A transaction candidate before direction resolution.

    ``amount`` is always positive. ``direction`` may be None until resolved from the
    running balance or the file-level sign convention.
    """

    transaction_date: date
    amount: Decimal
    direction: Direction | None
    description: str
    reference: str | None = None
    balance: Decimal | None = None
    signed_negative: bool = False  # amount carried a '-' sign / parentheses and nothing more explicit


@dataclass
class Transaction:
    row_number: int
    transaction_date: date
    amount: Decimal
    direction: Direction
    description: str
    reference: str | None
    running_balance: Decimal | None

    def to_json(self) -> dict[str, object]:
        return {
            "rowNumber": self.row_number,
            "transactionDate": self.transaction_date.isoformat(),
            "amount": format_money(self.amount),
            "direction": self.direction,
            "description": self.description,
            "reference": self.reference,
            "runningBalance": None if self.running_balance is None else format_money(self.running_balance),
        }


@dataclass
class ParseResult:
    detected_format: str
    rows: list[Transaction] = field(default_factory=list)

    @property
    def period_start(self) -> date | None:
        return min((r.transaction_date for r in self.rows), default=None)

    @property
    def period_end(self) -> date | None:
        return max((r.transaction_date for r in self.rows), default=None)

    def to_json(self) -> dict[str, object]:
        start, end = self.period_start, self.period_end
        return {
            "detectedFormat": self.detected_format,
            "periodStart": start.isoformat() if start else None,
            "periodEnd": end.isoformat() if end else None,
            "rows": [r.to_json() for r in self.rows],
        }


def format_money(value: Decimal) -> str:
    """Fixed-point string with exactly two decimals (no exponent, no grouping)."""
    return f"{value.quantize(Decimal('0.01')):f}"
