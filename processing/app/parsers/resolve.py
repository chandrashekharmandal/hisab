"""Turn RawRows into final Transactions: ordering, direction resolution, numbering."""

from __future__ import annotations

import re
from decimal import Decimal

from app.models import Direction, RawRow, Transaction

_OPENING_RE = re.compile(r"\b(opening\s+bal(ance)?|balance\s+b/?f|b/f\s+balance|brought\s+forward|balance\s+forward)\b", re.I)
_CLOSING_RE = re.compile(r"\b(closing\s+bal(ance)?|balance\s+c/?f|carried\s+forward)\b", re.I)


def is_opening_balance(description: str) -> bool:
    return bool(_OPENING_RE.search(description))


def is_balance_line(description: str) -> bool:
    return bool(_OPENING_RE.search(description) or _CLOSING_RE.search(description))


def clean_text(value: object) -> str:
    if value is None:
        return ""
    return " ".join(str(value).split())


def finalize(rows: list[RawRow], opening_balance: Decimal | None = None) -> list[Transaction]:
    """Order chronologically, resolve missing directions, assign 1-based row numbers.

    * Statement order is preserved; if the statement is newest-first (first date after
      last date) it is reversed so output is chronological. No sorting -- same-day order
      from the statement is kept.
    * Unresolved directions are inferred from the running balance delta where possible,
      otherwise from the file's sign convention: if any amount in the file carried a
      minus sign/parentheses, unsigned amounts are credits; otherwise they are debits
      (credit-card convention: plain = spend, ``Cr`` = credit).
    """
    if not rows:
        return []
    ordered = list(reversed(rows)) if rows[0].transaction_date > rows[-1].transaction_date else list(rows)

    sign_convention = any(r.signed_negative for r in ordered)
    default: Direction = "CREDIT" if sign_convention else "DEBIT"

    prev_balance = opening_balance
    result: list[Transaction] = []
    for i, r in enumerate(ordered, start=1):
        direction = r.direction
        if direction is None and prev_balance is not None and r.balance is not None:
            delta = r.balance - prev_balance
            if delta == r.amount:
                direction = "CREDIT"
            elif delta == -r.amount:
                direction = "DEBIT"
        if direction is None:
            direction = default
        result.append(
            Transaction(
                row_number=i,
                transaction_date=r.transaction_date,
                amount=r.amount,
                direction=direction,
                description=r.description,
                reference=r.reference,
                running_balance=r.balance,
            )
        )
        if r.balance is not None:
            prev_balance = r.balance
    return result
