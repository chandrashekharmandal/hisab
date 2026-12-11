from __future__ import annotations

from datetime import datetime
from typing import Any

from tests.helpers import xlsx_bytes


def test_xlsx_with_datetime_and_numeric_cells(upload: Any) -> None:
    data = xlsx_bytes(
        [
            ["TEST BANK - Account Statement"],
            ["Account No", "XXXX5678"],
            [],
            ["Txn Date", "Value Date", "Description", "Ref No", "Debit", "Credit", "Balance"],
            [datetime(2026, 10, 2), datetime(2026, 10, 2), "UPI/SWIGGY/629812345678", 629812345678, 450.1, None, 12000.5],
            ["03/10/2026", "03/10/2026", "SALARY", "N123", None, "1,20,000.00", 132000.6],
            [datetime(2026, 10, 4, 10, 30), None, "TINY", None, 0.1, None, 131999.9],
            [None, None, "Total", None, 450.2, 120000, None],
        ]
    )
    resp = upload(data, "statement.xlsx")
    assert resp.status_code == 200, resp.text
    body = resp.json()
    assert body["detectedFormat"] == "XLSX_GENERIC"
    assert body["periodStart"] == "2026-10-02" and body["periodEnd"] == "2026-10-04"
    rows = body["rows"]
    assert [(r["transactionDate"], r["amount"], r["direction"]) for r in rows] == [
        ("2026-10-02", "450.10", "DEBIT"),
        ("2026-10-03", "120000.00", "CREDIT"),
        ("2026-10-04", "0.10", "DEBIT"),
    ]
    assert rows[0]["reference"] == "629812345678"
    assert rows[0]["runningBalance"] == "12000.50"
    assert rows[2]["runningBalance"] == "131999.90"


def test_xlsx_detected_by_content_without_extension(upload: Any) -> None:
    data = xlsx_bytes([["Date", "Narration", "Amount", "Dr/Cr"], ["02/10/2026", "X", "10.00", "Cr"]])
    resp = upload(data, "download")
    assert resp.status_code == 200, resp.text
    assert resp.json()["rows"][0]["direction"] == "CREDIT"


def test_xlsx_without_header_is_unsupported(upload: Any) -> None:
    resp = upload(xlsx_bytes([["hello", "world"], [1, 2]]), "book.xlsx")
    assert resp.status_code == 422
    assert resp.json()["code"] == "UNSUPPORTED_FORMAT"


def test_truncated_xlsx_is_corrupt(upload: Any) -> None:
    data = xlsx_bytes([["Date", "Narration", "Amount"], ["02/10/2026", "X", "10.00"]])
    resp = upload(data[: len(data) // 2], "statement.xlsx")
    assert resp.status_code == 422
    assert resp.json()["code"] == "CORRUPT_FILE"
