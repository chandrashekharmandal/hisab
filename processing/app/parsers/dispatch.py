"""Format sniffing (extension + content) and dispatch to the right parser."""

from __future__ import annotations

import io
import zipfile
from pathlib import PurePosixPath

from app.errors import corrupt, no_transactions, unsupported
from app.models import ParseResult
from app.parsers import csv_parser, pdf_parser, xlsx_parser
from app.parsers.resolve import finalize
from app.parsers.tabular import MappedRows

_OLE_MAGIC = b"\xd0\xcf\x11\xe0\xa1\xb1\x1a\xe1"


def _extension(filename: str | None) -> str:
    if not filename:
        return ""
    return PurePosixPath(filename.replace("\\", "/")).suffix.lower()


def sniff(data: bytes, filename: str | None) -> str:
    """Return 'pdf', 'xlsx' or 'csv', or raise UNSUPPORTED_FORMAT / CORRUPT_FILE."""
    ext = _extension(filename)
    if b"%PDF-" in data[:1024]:
        return "pdf"
    if ext == ".pdf":
        raise corrupt("The file has a .pdf extension but is not a valid PDF.")

    if data[:4] == b"PK\x03\x04":
        try:
            names = zipfile.ZipFile(io.BytesIO(data)).namelist()
        except (zipfile.BadZipFile, OSError, ValueError):
            names = []
        if any(n.startswith("xl/") for n in names):
            return "xlsx"
        if ext == ".xlsx":
            raise corrupt("The file has a .xlsx extension but is not a valid workbook.")
        raise unsupported()
    if ext == ".xlsx":
        raise corrupt("The file has a .xlsx extension but is not a valid workbook.")
    if data[:8] == _OLE_MAGIC:
        raise unsupported("Legacy .xls/.doc files are not supported. Export the statement as XLSX, CSV or PDF.")

    if csv_parser.decode_text(data) is None:
        if ext == ".csv":
            raise corrupt("The file has a .csv extension but does not contain text.")
        raise unsupported()
    return "csv"


def parse_statement(data: bytes, filename: str | None, password: str | None) -> ParseResult:
    kind = sniff(data, filename)
    mapped: MappedRows | None
    if kind == "pdf":
        fmt, mapped = pdf_parser.parse_pdf(data, password)
    elif kind == "xlsx":
        fmt, mapped = xlsx_parser.FORMAT, xlsx_parser.parse_xlsx(data)
    else:
        text = csv_parser.decode_text(data)
        assert text is not None
        fmt, mapped = csv_parser.FORMAT, csv_parser.parse_csv(text)

    if mapped is None:
        raise unsupported("Unrecognised statement layout: no transaction header row was found.")
    rows = finalize(mapped.rows, mapped.opening_balance)
    if not rows:
        raise no_transactions()
    return ParseResult(detected_format=fmt, rows=rows)
