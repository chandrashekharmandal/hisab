"""CSV statements (comma / tab / semicolon / pipe delimited)."""

from __future__ import annotations

import csv
import io

from app.errors import corrupt
from app.parsers.tabular import MappedRows, map_table

DELIMITERS = (",", "\t", ";", "|")
FORMAT = "CSV_GENERIC"


def decode_text(data: bytes) -> str | None:
    """Decode bytes as text, or None if the content looks binary."""
    if data.startswith((b"\xff\xfe", b"\xfe\xff")):
        try:
            text = data.decode("utf-16")
        except UnicodeDecodeError:
            return None
    else:
        text = None
        for enc in ("utf-8-sig", "cp1252", "latin-1"):
            try:
                text = data.decode(enc)
                break
            except UnicodeDecodeError:
                continue
        if text is None:  # pragma: no cover - latin-1 always decodes
            return None
    if "\x00" in text:
        return None
    sample = text[:65536]
    if sample:
        control = sum(1 for ch in sample if ord(ch) < 32 and ch not in "\t\r\n\f")
        if control / len(sample) > 0.01:
            return None
    return text


def parse_csv(text: str) -> MappedRows | None:
    """Try each delimiter; the first one under which a header row is found wins."""
    for delimiter in DELIMITERS:
        try:
            rows = list(csv.reader(io.StringIO(text, newline=""), delimiter=delimiter))
        except csv.Error as exc:
            raise corrupt("The CSV file could not be read.") from exc
        mapped = map_table(rows)
        if mapped is not None:
            return mapped
    return None
