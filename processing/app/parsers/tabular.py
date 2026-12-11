"""Header-driven mapping of tabular rows (CSV, XLSX, PDF tables) into RawRows."""

from __future__ import annotations

import re
from collections.abc import Iterable, Sequence
from dataclasses import dataclass, field
from datetime import date, datetime
from decimal import Decimal

from app.models import Direction, RawRow
from app.parsers.amounts import Amount, parse_amount, parse_indicator
from app.parsers.dates import parse_date
from app.parsers.resolve import clean_text, is_balance_line, is_opening_balance

HEADER_SCAN_ROWS = 30

# Normalised header synonyms (see _norm). First matching column wins per role.
SYNONYMS: dict[str, set[str]] = {
    "date": {"date", "txndate", "transactiondate", "trandate", "transdate", "txndt", "trandt",
             "postingdate", "postdate", "bookingdate"},
    "value_date": {"valuedate", "valuedt", "valuedte"},
    "description": {"narration", "description", "particulars", "remarks", "transactionremarks",
                    "details", "transactiondetails", "transactiondescription", "transactionparticulars"},
    "debit": {"withdrawalamt", "withdrawalamount", "withdrawal", "withdrawals", "debit", "debitamount",
              "debits", "dr", "debitamt", "withdrawalamtdr", "withdrawaldr"},
    "credit": {"depositamt", "depositamount", "deposit", "deposits", "credit", "creditamount", "credits",
               "cr", "creditamt", "depositamtcr", "depositcr"},
    "amount": {"amount", "transactionamount", "txnamount", "tranamount", "amt", "txnamt"},
    "indicator": {"dr/cr", "cr/dr", "type", "drcr", "crdr", "debit/credit", "credit/debit",
                  "transactiontype", "txntype", "trantype"},
    "balance": {"balance", "closingbalance", "availablebalance", "runningbalance", "availablebal",
                "balanceamt", "balanceamount", "closingbal"},
    "reference": {"chq/refno", "refno", "reference", "referenceno", "chequeno", "utr", "utrno", "chqno",
                  "refno/chequeno", "chequeno/refno", "chq/refnumber", "referencenumber", "chequenumber",
                  "chq/ref", "refnumber", "chqrefno", "transactionid", "txnid"},
}
_LOOKUP = {name: role for role, names in SYNONYMS.items() for name in names}


def _norm(cell: object) -> str:
    if not isinstance(cell, str):
        return ""
    s = re.sub(r"\(.*?\)", "", cell.lower())  # drop "(INR)", "(₹)" etc.
    s = re.sub(r"[^a-z0-9/]", "", s)
    if s.endswith("inr") and len(s) > 3:
        s = s[:-3]
    return s.strip("/")


@dataclass
class HeaderMap:
    columns: dict[str, int] = field(default_factory=dict)
    width: int = 0

    @property
    def date_col(self) -> int:
        return self.columns.get("date", self.columns.get("value_date", -1))

    def get(self, row: Sequence[object], role: str) -> object:
        idx = self.columns.get(role)
        if idx is None or idx >= len(row):
            return None
        return row[idx]


def detect_header(row: Sequence[object]) -> HeaderMap | None:
    columns: dict[str, int] = {}
    for idx, cell in enumerate(row):
        role = _LOOKUP.get(_norm(cell))
        if role and role not in columns:
            columns[role] = idx
    has_date = "date" in columns or "value_date" in columns
    has_money = any(k in columns for k in ("debit", "credit", "amount"))
    if not (has_date and has_money):
        return None
    return HeaderMap(columns, len(row))


def find_header(rows: Sequence[Sequence[object]], limit: int = HEADER_SCAN_ROWS) -> tuple[int, HeaderMap] | None:
    for i, row in enumerate(rows[:limit]):
        hm = detect_header(row)
        if hm is not None:
            return i, hm
    return None


def _blank(cell: object) -> bool:
    return cell is None or (isinstance(cell, str) and not cell.strip())


def _is_separator(row: Sequence[object]) -> bool:
    text = "".join(str(c) for c in row if not _blank(c))
    return not text or bool(re.fullmatch(r"[\s*\-=_.]+", text))


def _reference(value: object) -> str | None:
    if value is None:
        return None
    if isinstance(value, float) and value.is_integer():
        value = int(value)
    if isinstance(value, (datetime, date)):
        return None
    s = clean_text(value)
    return s if s and s not in {"-", "--"} else None


@dataclass
class MappedRows:
    rows: list[RawRow]
    opening_balance: Decimal | None = None


class TableMapper:
    """Stateful mapper so PDF tables split across pages can share one header."""

    def __init__(self, header: HeaderMap) -> None:
        self.header = header
        self.rows: list[RawRow] = []
        self.opening_balance: Decimal | None = None
        self.stopped = False

    def feed(self, data_rows: Iterable[Sequence[object]], allow_continuation_text: bool = False) -> None:
        h = self.header
        for row in data_rows:
            if self.stopped:
                return
            if _is_separator(row):
                continue
            if detect_header(row) is not None:  # repeated header (e.g. on a new PDF page)
                continue
            date_cell = row[h.date_col] if h.date_col < len(row) else None
            txn_date = parse_date(date_cell)
            if txn_date is None and "date" in h.columns and "value_date" in h.columns:
                txn_date = parse_date(h.get(row, "value_date"))
            if txn_date is None:
                if self._is_continuation(row, date_cell) and allow_continuation_text:
                    extra = clean_text(h.get(row, "description"))
                    self.rows[-1].description = f"{self.rows[-1].description} {extra}".strip()
                    continue
                if self.rows:  # footer / summary after transactions => stop
                    self.stopped = True
                    return
                continue  # junk before the first transaction
            self._map_row(row, txn_date)

    def _is_continuation(self, row: Sequence[object], date_cell: object) -> bool:
        if not self.rows or not _blank(date_cell):
            return False
        h = self.header
        if _blank(h.get(row, "description")):
            return False
        return all(_blank(h.get(row, r)) for r in ("debit", "credit", "amount", "balance"))

    def _map_row(self, row: Sequence[object], txn_date: date) -> None:
        h = self.header
        description = clean_text(h.get(row, "description"))
        balance_amt = parse_amount(h.get(row, "balance"))
        balance = balance_amt.signed if balance_amt else None

        if is_balance_line(description):
            if is_opening_balance(description) and balance is not None and not self.rows:
                self.opening_balance = balance
            return

        amount: Amount | None
        direction: Direction | None = None
        signed_negative = False
        if "debit" in h.columns or "credit" in h.columns:
            debit = parse_amount(h.get(row, "debit"))
            credit = parse_amount(h.get(row, "credit"))
            has_d = debit is not None and debit.value != 0
            has_c = credit is not None and credit.value != 0
            if has_d and has_c:
                return  # ambiguous row; never guess
            if has_d:
                amount, direction = debit, "DEBIT"
            elif has_c:
                amount, direction = credit, "CREDIT"
            else:
                amount = None
            # Column semantics win: banks sometimes print withdrawals as "-450.00".
            if amount is None and "amount" in h.columns:
                amount, direction, signed_negative = self._single(row)
        else:
            amount, direction, signed_negative = self._single(row)

        if amount is None or amount.value == 0:
            if balance is not None and not self.rows and self.opening_balance is None:
                self.opening_balance = balance  # opening-balance style row with no amount
            return
        self.rows.append(
            RawRow(
                transaction_date=txn_date,
                amount=amount.value,
                direction=direction,
                description=description,
                reference=_reference(h.get(row, "reference")),
                balance=balance,
                signed_negative=signed_negative,
            )
        )

    def _single(self, row: Sequence[object]) -> tuple[Amount | None, Direction | None, bool]:
        h = self.header
        amount = parse_amount(h.get(row, "amount"))
        if amount is None:
            return None, None, False
        indicator = parse_indicator(h.get(row, "indicator")) or amount.marker
        if indicator == "DR":
            return amount, "DEBIT", False
        if indicator == "CR":
            return amount, "CREDIT", False
        if amount.sign == "-":
            return amount, "DEBIT", True
        if amount.sign == "+":
            return amount, "CREDIT", False
        return amount, None, False


def map_table(rows: Sequence[Sequence[object]]) -> MappedRows | None:
    """Find a header in ``rows`` and map everything below it. None => no header found."""
    found = find_header(rows)
    if found is None:
        return None
    idx, header = found
    mapper = TableMapper(header)
    mapper.feed(rows[idx + 1:])
    return MappedRows(mapper.rows, mapper.opening_balance)
