from __future__ import annotations

from typing import Any

import pytest

from tests.helpers import encrypt_pdf, table_pdf, text_pdf

PASSWORD = "Abcd1990-x!"

BANK_TEXT_LINES = [
    "TEST BANK LIMITED",
    "Statement of Account for the period 01/10/2026 to 31/10/2026",
    "Account Number: XXXXXXXX4321",
    ["Date", "Value Date", "Narration", "Withdrawal", "Deposit", "Balance"],
    "Opening Balance 12,450.50",
    ["02/10/2026", "02/10/2026", "UPI/SWIGGY/629812345678", "450.00", "", "12,000.50"],
    ["05/10/2026", "05/10/2026", "NEFT/ACME PAYROLL", "", "1,20,000.00", "1,32,000.50"],
    ["09/10/2026", "09/10/2026", "POS/BIGBASKET", "1,999.99", "", "1,30,000.51"],
    "Closing Balance 1,30,000.51",
    "Page 1 of 1",
]
BANK_COLS = [24, 24, 62, 26, 28, 26]


def _bank_text_pdf() -> bytes:
    return text_pdf(BANK_TEXT_LINES, BANK_COLS)


def test_text_pdf_bank_statement_uses_balance_delta(upload: Any) -> None:
    resp = upload(_bank_text_pdf(), "statement.pdf")
    assert resp.status_code == 200, resp.text
    body = resp.json()
    assert body["detectedFormat"] == "PDF_TEXT"
    assert body["periodStart"] == "2026-10-02" and body["periodEnd"] == "2026-10-09"
    assert [(r["transactionDate"], r["amount"], r["direction"], r["runningBalance"]) for r in body["rows"]] == [
        ("2026-10-02", "450.00", "DEBIT", "12000.50"),
        ("2026-10-05", "120000.00", "CREDIT", "132000.50"),
        ("2026-10-09", "1999.99", "DEBIT", "130000.51"),
    ]
    assert body["rows"][0]["description"] == "UPI/SWIGGY/629812345678"
    assert body["rows"][0]["reference"] is None


def test_credit_card_pdf_cr_suffix(upload: Any) -> None:
    lines = [
        "TEST BANK CREDIT CARD STATEMENT",
        "Card Number: XXXX XXXX XXXX 1234",
        "Statement Date 31/10/2026   Payment Due Date 20/11/2026",
        "Total Amount Due Rs. 2,684.00",
        ["Date", "Transaction Details", "Amount (in Rs.)"],
        ["02 Oct 2026", "AMAZON PAY INDIA BANGALORE", "1,234.00"],
        ["05 Oct 2026", "PAYMENT RECEIVED - THANK YOU", "5,000.00 Cr"],
        ["11 Oct 2026", "SWIGGY BANGALORE", "450.00"],
        ["12 Oct 2026", "REFUND SWIGGY", "450.00 CR"],
        ["20 Oct 2026", "IRCTC NEW DELHI", "1,000.00"],
    ]
    resp = upload(text_pdf(lines, [30, 110, 50]), "card.pdf")
    assert resp.status_code == 200, resp.text
    body = resp.json()
    assert body["detectedFormat"] == "PDF_TEXT"
    assert [(r["amount"], r["direction"]) for r in body["rows"]] == [
        ("1234.00", "DEBIT"),
        ("5000.00", "CREDIT"),
        ("450.00", "DEBIT"),
        ("450.00", "CREDIT"),
        ("1000.00", "DEBIT"),
    ]
    assert body["rows"][0]["description"] == "AMAZON PAY INDIA BANGALORE"


def test_table_pdf(upload: Any) -> None:
    rows = [
        ["Date", "Narration", "Chq./Ref.No.", "Withdrawal Amt.", "Deposit Amt.", "Closing Balance"],
        ["02/10/26", "UPI-SWIGGY-629812345678", "0000629812345678", "450.00", "", "12,000.50"],
        ["05/10/26", "NEFT CR-ACME PAYROLL", "N278261234567", "", "1,20,000.00", "1,32,000.50"],
        ["07/10/26", "ATW-CASH WITHDRAWAL", "0000000000004567", "2,000.00", "", "1,30,000.50"],
    ]
    data = table_pdf(["TEST BANK", "Account No : XXXXXXXX1234"], rows, ["Generated on 08/11/2026"])
    resp = upload(data, "table.pdf")
    assert resp.status_code == 200, resp.text
    body = resp.json()
    assert body["detectedFormat"] == "PDF_TABLE"
    assert [(r["amount"], r["direction"], r["reference"]) for r in body["rows"]] == [
        ("450.00", "DEBIT", "0000629812345678"),
        ("120000.00", "CREDIT", "N278261234567"),
        ("2000.00", "DEBIT", "0000000000004567"),
    ]
    assert body["rows"][2]["runningBalance"] == "130000.50"


@pytest.mark.parametrize("algorithm", ["AES-256", "RC4-128"])
def test_encrypted_pdf_password_flow(upload: Any, algorithm: str) -> None:
    data = encrypt_pdf(_bank_text_pdf(), PASSWORD, algorithm)

    resp = upload(data, "locked.pdf")
    assert resp.status_code == 422
    assert resp.json()["code"] == "PASSWORD_REQUIRED"

    resp = upload(data, "locked.pdf", password="")
    assert resp.status_code == 422
    assert resp.json()["code"] == "PASSWORD_REQUIRED"

    resp = upload(data, "locked.pdf", password="wrong-password")
    assert resp.status_code == 422
    assert resp.json()["code"] == "WRONG_PASSWORD"

    resp = upload(data, "locked.pdf", password=PASSWORD)
    assert resp.status_code == 200, resp.text
    assert len(resp.json()["rows"]) == 3


def test_password_on_unencrypted_pdf_is_ignored(upload: Any) -> None:
    resp = upload(_bank_text_pdf(), "statement.pdf", password="anything")
    assert resp.status_code == 200


def test_corrupt_bytes_with_pdf_extension(upload: Any) -> None:
    resp = upload(b"\x00\x01\x02 this is not a pdf at all", "statement.pdf")
    assert resp.status_code == 422
    assert resp.json()["code"] == "CORRUPT_FILE"


def test_pdf_header_but_broken_body(upload: Any) -> None:
    resp = upload(b"%PDF-1.7\n1 0 obj << /Garbage >>\n%%EOF", "statement.pdf")
    assert resp.status_code == 422
    assert resp.json()["code"] == "CORRUPT_FILE"


def test_truncated_pdf(upload: Any) -> None:
    data = _bank_text_pdf()
    resp = upload(data[:300], "statement.pdf")
    assert resp.status_code == 422
    assert resp.json()["code"] == "CORRUPT_FILE"


def test_pdf_without_transactions(upload: Any) -> None:
    resp = upload(text_pdf(["Dear customer,", "Your statement is attached.", "Regards"]), "letter.pdf")
    assert resp.status_code == 422
    assert resp.json()["code"] == "NO_TRANSACTIONS_FOUND"


def test_multi_page_table_pdf_with_repeated_headers(upload: Any) -> None:
    rows = [["Date", "Narration", "Ref", "Withdrawal", "Deposit", "Balance"]]
    for i in range(90):  # long enough to span several pages; fpdf2 repeats the heading row
        rows.append([f"{(i % 28) + 1:02d}/10/2026", f"TXN {i} WITH A LONG NARRATION THAT WRAPS IN THE CELL", f"R{i}", "10.25", "", "1,000.00"])
    resp = upload(table_pdf(["TEST BANK"], rows), "long.pdf")
    assert resp.status_code == 200, resp.text
    body = resp.json()
    assert body["detectedFormat"] == "PDF_TABLE"
    assert len(body["rows"]) == 90
    assert body["rows"][89]["description"] == "TXN 89 WITH A LONG NARRATION THAT WRAPS IN THE CELL"
    assert body["rows"][89]["rowNumber"] == 90
