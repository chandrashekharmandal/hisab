"""Synthetic fixture builders. All data here is invented -- never real personal data."""

from __future__ import annotations

import io
from collections.abc import Sequence

from fpdf import FPDF
from pypdf import PdfReader, PdfWriter


def text_pdf(lines: Sequence[str | Sequence[str]], col_widths: Sequence[float] | None = None) -> bytes:
    """A text-only PDF. Each line is either a string or a list of column strings."""
    pdf = FPDF()
    pdf.add_page()
    pdf.set_font("Helvetica", size=9)
    for line in lines:
        if isinstance(line, str):
            pdf.cell(0, 6, line, new_x="LMARGIN", new_y="NEXT")
        else:
            widths = col_widths or [190 / len(line)] * len(line)
            for text, w in zip(line, widths):
                align = "R" if text[:1].isdigit() and "." in text and "/" not in text else "L"
                pdf.cell(w, 6, text, align=align)
            pdf.ln(6)
    return bytes(pdf.output())


def table_pdf(preamble: Sequence[str], rows: Sequence[Sequence[str]], footer: Sequence[str] = ()) -> bytes:
    """A PDF with a ruled table (cell borders) that pdfplumber's table finder can detect."""
    pdf = FPDF()
    pdf.add_page()
    pdf.set_font("Helvetica", size=8)
    for line in preamble:
        pdf.cell(0, 6, line, new_x="LMARGIN", new_y="NEXT")
    with pdf.table(col_widths=(22, 60, 30, 26, 26, 26), text_align="LEFT", first_row_as_headings=True) as table:
        for row in rows:
            r = table.row()
            for cell in row:
                r.cell(cell)
    for line in footer:
        pdf.cell(0, 6, line, new_x="LMARGIN", new_y="NEXT")
    return bytes(pdf.output())


def encrypt_pdf(data: bytes, user_password: str, algorithm: str = "AES-256") -> bytes:
    writer = PdfWriter(clone_from=PdfReader(io.BytesIO(data)))
    writer.encrypt(user_password=user_password, owner_password=user_password + "-owner", algorithm=algorithm)
    out = io.BytesIO()
    writer.write(out)
    return out.getvalue()


def xlsx_bytes(rows: Sequence[Sequence[object]]) -> bytes:
    import openpyxl

    wb = openpyxl.Workbook()
    ws = wb.active
    assert ws is not None
    ws.title = "Statement"
    for row in rows:
        ws.append(list(row))
    out = io.BytesIO()
    wb.save(out)
    return out.getvalue()
