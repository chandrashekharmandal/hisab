"""XLSX statements via openpyxl (first sheet with a recognisable header)."""

from __future__ import annotations

import io
import warnings
import zipfile

from app.errors import corrupt
from app.parsers.tabular import MappedRows, map_table

FORMAT = "XLSX_GENERIC"


def parse_xlsx(data: bytes) -> MappedRows | None:
    import openpyxl
    from openpyxl.utils.exceptions import InvalidFileException

    with warnings.catch_warnings():
        warnings.simplefilter("ignore")  # openpyxl style warnings are noise
        try:
            wb = openpyxl.load_workbook(io.BytesIO(data), read_only=True, data_only=True)
        except (zipfile.BadZipFile, InvalidFileException, KeyError, OSError, ValueError, EOFError) as exc:
            raise corrupt("The XLSX file could not be opened.") from exc
        try:
            for ws in wb.worksheets:
                try:
                    rows = [tuple(r) for r in ws.iter_rows(values_only=True)]
                except (zipfile.BadZipFile, KeyError, OSError, ValueError, EOFError) as exc:
                    raise corrupt("The XLSX file could not be read.") from exc
                mapped = map_table(rows)
                if mapped is not None:
                    return mapped
        finally:
            wb.close()
    return None
