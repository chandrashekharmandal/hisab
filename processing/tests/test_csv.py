from __future__ import annotations

from decimal import Decimal
from typing import Any

HDFC_LIKE = """\
HDFC BANK Ltd.,,,,,,
Account Holder : TEST USER,,,,,,
Account No : XXXXXXXX1234,,,,,,
Statement From : 01/10/2026 To : 31/10/2026,,,,,,
,,,,,,
Date,Narration,Chq./Ref.No.,Value Dt,Withdrawal Amt.,Deposit Amt.,Closing Balance
********,********,********,********,********,********,********
02/10/26,UPI-SWIGGY-SWIGGY@ICICI-629812345678,0000629812345678,02/10/26,450.00,,"12,000.50"
05/10/26,NEFT CR-ACME PAYROLL LTD,N278261234567,05/10/26,,"1,20,000.00","1,32,000.50"
07/10/26,ATW-512345XXXXXX6789-S1ANMU12,0000000000004567,07/10/26,"2,000.00",,"1,30,000.50"
,,,,,,
STATEMENT SUMMARY :-,,,,,,
Opening Balance,Dr Count,Cr Count,Debits,Credits,Closing Bal,
"12,450.50",2,1,"2,450.00","1,20,000.00","1,30,000.50",
"""


def _ok(resp: Any) -> dict[str, Any]:
    assert resp.status_code == 200, resp.text
    return resp.json()


def test_hdfc_like_csv(upload: Any) -> None:
    body = _ok(upload(HDFC_LIKE.encode(), "Acct_Statement.csv"))
    assert body["detectedFormat"] == "CSV_GENERIC"
    assert body["periodStart"] == "2026-10-02"
    assert body["periodEnd"] == "2026-10-07"
    rows = body["rows"]
    assert [r["rowNumber"] for r in rows] == [1, 2, 3]
    assert rows[0] == {
        "rowNumber": 1,
        "transactionDate": "2026-10-02",
        "amount": "450.00",
        "direction": "DEBIT",
        "description": "UPI-SWIGGY-SWIGGY@ICICI-629812345678",
        "reference": "0000629812345678",
        "runningBalance": "12000.50",
    }
    assert rows[1]["amount"] == "120000.00" and rows[1]["direction"] == "CREDIT"
    assert rows[2]["amount"] == "2000.00" and rows[2]["direction"] == "DEBIT"
    assert rows[2]["runningBalance"] == "130000.50"


SBI_LIKE = """\
Account Name       :,Test User
Account Number     :,00000012345678
Branch             :,TEST BRANCH
Balance as on 1 Oct 2026  :,"25,000.00"
,
Txn Date,Value Date,Description,Ref No./Cheque No.,        Debit,Credit,Balance
1 Oct 2026,1 Oct 2026,BY TRANSFER-UPI/CR/627512345678/TEST PAYER,TRANSFER FROM 1234,," 1,500.00"," 26,500.00"
3 Oct 2026,3 Oct 2026,TO TRANSFER-UPI/DR/627598765432/GROCER/,TRANSFER TO 5678," 799.50",," 25,700.50"
15 Oct 2026,15 Oct 2026,ATM WDL-ATM CASH 1234 TEST ATM,," 5,000.00",," 20,700.50"
**This is a computer generated statement and does not require a signature.
"""


def test_sbi_like_csv(upload: Any) -> None:
    rows = _ok(upload(SBI_LIKE.encode(), "sbi.csv"))["rows"]
    assert [(r["transactionDate"], r["amount"], r["direction"]) for r in rows] == [
        ("2026-10-01", "1500.00", "CREDIT"),
        ("2026-10-03", "799.50", "DEBIT"),
        ("2026-10-15", "5000.00", "DEBIT"),
    ]
    assert rows[0]["reference"] == "TRANSFER FROM 1234"
    assert rows[2]["reference"] is None
    assert rows[2]["runningBalance"] == "20700.50"


ICICI_LIKE = """\
DETAILED STATEMENT,,,,,,
Transactions List - TEST USER - XXXXXXXX9012,,,,,,
,,,,,,
S No.,Transaction Date,Value Date,Transaction Remarks,Amount (INR),Cr/Dr,Balance (INR)
1,02-10-2026,02-10-2026,UPI/629812345678/Swiggy/swiggy@axis,450.00,DR,"12,000.50"
2,04-10-2026,04-10-2026,NEFT-ACME LTD-SALARY OCT,"85,000.00",CR,"97,000.50"
3,06-10-2026,06-10-2026,BIL/ONL/000123/ELECTRICITY,"1,234.56",Dr,"95,765.94"
"""


def test_icici_like_csv_amount_plus_indicator(upload: Any) -> None:
    rows = _ok(upload(ICICI_LIKE.encode(), "OpTransactionHistory.csv"))["rows"]
    assert [(r["amount"], r["direction"]) for r in rows] == [
        ("450.00", "DEBIT"),
        ("85000.00", "CREDIT"),
        ("1234.56", "DEBIT"),
    ]
    assert rows[1]["description"] == "NEFT-ACME LTD-SALARY OCT"


SIGNED = """\
Date,Description,Amount,Balance
2026-10-01,Opening Balance,,"1,000.00"
2026-10-02,Coffee,-0.10,999.90
2026-10-03,Refund,0.20,"1,000.10"
2026-10-04,Rent,"-25,000.00","-23,999.90"
2026-10-05,Salary,"1,20,000.50","96,000.60"
"""


def test_sign_based_amounts(upload: Any) -> None:
    rows = _ok(upload(SIGNED.encode(), "export.csv"))["rows"]
    assert [(r["amount"], r["direction"]) for r in rows] == [
        ("0.10", "DEBIT"),
        ("0.20", "CREDIT"),
        ("25000.00", "DEBIT"),
        ("120000.50", "CREDIT"),
    ]
    assert rows[2]["runningBalance"] == "-23999.90"


def test_amounts_are_exact_decimals(upload: Any) -> None:
    rows = _ok(upload(SIGNED.encode(), "export.csv"))["rows"]
    total = sum((Decimal(r["amount"]) for r in rows[:2]), Decimal("0"))
    assert total == Decimal("0.30")
    for r in rows:
        whole, frac = r["amount"].split(".")
        assert len(frac) == 2 and not r["amount"].startswith("-")


CARD_CSV = """\
Date,Transaction Details,Amount
02/10/2026,AMAZON PAY INDIA,"1,234.00"
05/10/2026,PAYMENT RECEIVED - THANK YOU,"5,000.00 Cr"
08/10/2026,IRCTC TICKET,₹ 450
"""


def test_card_style_csv_cr_suffix(upload: Any) -> None:
    rows = _ok(upload(CARD_CSV.encode(), "card.csv"))["rows"]
    assert [(r["amount"], r["direction"]) for r in rows] == [
        ("1234.00", "DEBIT"),
        ("5000.00", "CREDIT"),
        ("450.00", "DEBIT"),
    ]


def test_indian_digit_grouping(upload: Any) -> None:
    csv_text = 'Date,Narration,Withdrawal,Deposit,Balance\n02/10/2026,BIG,"12,34,567.89",,"1,00,00,000.00"\n'
    rows = _ok(upload(csv_text.encode(), "s.csv"))["rows"]
    assert rows[0]["amount"] == "1234567.89"
    assert rows[0]["runningBalance"] == "10000000.00"


def test_reverse_chronological_statement_is_output_chronologically(upload: Any) -> None:
    csv_text = (
        "Date,Narration,Debit,Credit,Balance\n"
        "05/10/2026,C,100.00,,700.00\n"
        "03/10/2026,B,,300.00,800.00\n"
        "01/10/2026,A,200.00,,500.00\n"
    )
    rows = _ok(upload(csv_text.encode(), "s.csv"))["rows"]
    assert [r["description"] for r in rows] == ["A", "B", "C"]
    assert [r["rowNumber"] for r in rows] == [1, 2, 3]


def test_tab_delimited_utf8_bom_without_extension(upload: Any) -> None:
    csv_text = "﻿Tran Date\tParticulars\tDr\tCr\tBalance\n02-Oct-26\tPOS SHOP\t99.99\t\t900.01\n"
    body = _ok(upload(csv_text.encode("utf-8"), "statement"))
    assert body["rows"][0]["transactionDate"] == "2026-10-02"
    assert body["rows"][0]["amount"] == "99.99"


def test_value_date_used_when_no_transaction_date(upload: Any) -> None:
    csv_text = "Value Date,Remarks,Withdrawal Amount,Deposit Amount\n02.10.2026,X,10.00,\n"
    rows = _ok(upload(csv_text.encode(), "s.csv"))["rows"]
    assert rows[0]["transactionDate"] == "2026-10-02"


def test_transaction_date_preferred_over_value_date(upload: Any) -> None:
    csv_text = "Value Date,Txn Date,Details,Debit Amount,Credit Amount\n05/10/2026,02/10/2026,X,10.00,\n"
    rows = _ok(upload(csv_text.encode(), "s.csv"))["rows"]
    assert rows[0]["transactionDate"] == "2026-10-02"


def test_header_only_csv_is_no_transactions(upload: Any) -> None:
    resp = upload(b"Date,Narration,Withdrawal Amt.,Deposit Amt.,Closing Balance\n", "empty.csv")
    assert resp.status_code == 422
    assert resp.json()["code"] == "NO_TRANSACTIONS_FOUND"


def test_unrecognised_csv_layout_is_unsupported(upload: Any) -> None:
    resp = upload(b"name,age\nalice,30\n", "people.csv")
    assert resp.status_code == 422
    assert resp.json()["code"] == "UNSUPPORTED_FORMAT"
