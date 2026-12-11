"""PDF statements via pdfplumber: table extraction first, then text-line fallback.

Error mapping (verified against pdfplumber 0.11 / pdfminer.six 20260107): pdfplumber.open
raises ``PdfminerException`` whose ``args[0]`` is the original pdfminer exception.
``PDFPasswordIncorrect`` is raised both when no password is supplied for an encrypted
file and when the supplied password is wrong; ``PDFSyntaxError`` / ``PSEOF`` etc. for
damaged files.
"""

from __future__ import annotations

import io
import logging
import re
from dataclasses import dataclass, field
from decimal import Decimal

from app.errors import ParseError, corrupt, password_required, unsupported, wrong_password
from app.models import Direction, RawRow
from app.parsers.amounts import parse_amount
from app.parsers.dates import match_leading_date
from app.parsers.resolve import clean_text, is_balance_line, is_opening_balance
from app.parsers.tabular import MappedRows, TableMapper, find_header

# pdfminer can be chatty at DEBUG/INFO and may echo content; keep it quiet.
for _name in ("pdfminer", "pdfplumber"):
    logging.getLogger(_name).setLevel(logging.ERROR)

FORMAT_TABLE = "PDF_TABLE"
FORMAT_TEXT = "PDF_TEXT"
MAX_PAGES = 500

_AMT = r"(?:(?:₹|INR|Rs\.?)\s*)?\(?[-+]?(?:\d{1,3}(?:,\d{2,3})+|\d+)\.\d{2}\)?-?(?:\s?(?:Cr|Dr|CR|DR|cr|dr)\b\.?)?"
_AMT_RE = re.compile(_AMT)
_LINE_TAIL_RE = re.compile(rf"^(?P<desc>.*?)\s+(?P<amts>{_AMT}(?:\s+{_AMT}){{0,2}})\s*$")


@dataclass
class _Extracted:
    tables: list[list[list[object]]] = field(default_factory=list)
    lines: list[str] = field(default_factory=list)


def _open_and_extract(data: bytes, password: str | None) -> _Extracted:
    import pdfplumber
    from pdfminer.pdfdocument import PDFEncryptionError, PDFPasswordIncorrect
    from pdfplumber.utils.exceptions import PdfminerException

    def classify(exc: BaseException) -> Exception:
        inner = exc.args[0] if isinstance(exc, PdfminerException) and exc.args else exc
        if isinstance(inner, PDFPasswordIncorrect):
            return wrong_password() if password else password_required()
        if isinstance(inner, PDFEncryptionError):
            return unsupported("This PDF uses an unsupported encryption method.")
        return corrupt("The PDF file could not be read.")

    try:
        pdf = pdfplumber.open(io.BytesIO(data), password=password or "")
    except Exception as exc:  # noqa: BLE001 - every open failure maps to a contract code
        raise classify(exc) from exc

    out = _Extracted()
    with pdf:
        try:
            pages = pdf.pages
            if len(pages) > MAX_PAGES:
                raise unsupported(f"PDF has more than {MAX_PAGES} pages.")
            for page in pages:
                for table in page.extract_tables():
                    out.tables.append([list(r) for r in table])
                text = page.extract_text() or ""
                out.lines.extend(text.splitlines())
                page.close()
        except Exception as exc:  # noqa: BLE001
            if isinstance(exc, ParseError):
                raise
            raise classify(exc) from exc
    return out


def _from_tables(tables: list[list[list[object]]]) -> MappedRows:
    mapper: TableMapper | None = None
    for table in tables:
        if not table:
            continue
        found = find_header(table)
        if found is not None:
            idx, header = found
            if mapper is None:
                mapper = TableMapper(header)
            elif header.columns != mapper.header.columns:
                continue  # a different table (e.g. summary box)
            body = table[idx + 1:]
        elif mapper is not None and len(table[0]) == mapper.header.width:
            body = table  # continuation of the transaction table on a later page
        else:
            continue
        mapper.stopped = False
        mapper.feed(body, allow_continuation_text=True)
    if mapper is None:
        return MappedRows([])
    return MappedRows(mapper.rows, mapper.opening_balance)


def _from_text(lines: list[str]) -> MappedRows:
    rows: list[RawRow] = []
    opening: Decimal | None = None
    for line in lines:
        hit = match_leading_date(line)
        if hit is None:
            # Undated "Opening Balance  12,450.50" line seeds balance-delta inference.
            if not rows and opening is None and is_opening_balance(line):
                found = [parse_amount(t.group(0)) for t in _AMT_RE.finditer(line)]
                if found and found[-1] is not None:
                    opening = found[-1].signed
            continue
        txn_date, rest = hit
        second = match_leading_date(rest)  # optional value date column
        if second is not None:
            rest = second[1]
        m = _LINE_TAIL_RE.match(rest)
        if m is None:
            continue
        description = clean_text(m.group("desc"))
        tokens = [parse_amount(t.group(0)) for t in _AMT_RE.finditer(m.group("amts"))]
        if any(t is None for t in tokens) or not tokens:
            continue
        amounts = [t for t in tokens if t is not None]

        if is_balance_line(description):
            if is_opening_balance(description) and not rows:
                opening = amounts[-1].signed
            continue

        direction: Direction | None = None
        signed_negative = False
        balance: Decimal | None = None
        if len(amounts) == 3:
            debit, credit, bal = amounts
            balance = bal.signed
            if debit.value != 0 and credit.value == 0:
                amount, direction = debit, "DEBIT"
            elif credit.value != 0 and debit.value == 0:
                amount, direction = credit, "CREDIT"
            else:
                continue  # ambiguous
        else:
            amount = amounts[0]
            if len(amounts) == 2:
                balance = amounts[1].signed
            if amount.marker == "DR":
                direction = "DEBIT"
            elif amount.marker == "CR":
                direction = "CREDIT"
            elif amount.sign == "-":
                direction, signed_negative = "DEBIT", True
            elif amount.sign == "+":
                direction = "CREDIT"
        if amount.value == 0:
            continue
        rows.append(
            RawRow(
                transaction_date=txn_date,
                amount=amount.value,
                direction=direction,
                description=description,
                reference=None,
                balance=balance,
                signed_negative=signed_negative,
            )
        )
    return MappedRows(rows, opening)


def parse_pdf(data: bytes, password: str | None) -> tuple[str, MappedRows]:
    extracted = _open_and_extract(data, password)
    from_tables = _from_tables(extracted.tables)
    if from_tables.rows:
        return FORMAT_TABLE, from_tables
    return FORMAT_TEXT, _from_text(extracted.lines)

