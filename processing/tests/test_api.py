from __future__ import annotations

import io
import logging
import os
import zipfile
from typing import Any

import pytest
from fastapi.testclient import TestClient

from app.main import MAX_FILE_BYTES
from tests.helpers import encrypt_pdf, text_pdf

SIMPLE_CSV = b"Date,Narration,Withdrawal Amt.,Deposit Amt.,Closing Balance\n02/10/2026,UPI-SECRETSHOP,450.00,,12000.50\n"


def test_health(client: TestClient) -> None:
    resp = client.get("/health")
    assert resp.status_code == 200
    assert resp.json() == {"status": "ok"}


def test_success_shape(upload: Any) -> None:
    resp = upload(SIMPLE_CSV, "s.csv")
    assert resp.status_code == 200
    body = resp.json()
    assert set(body) == {"detectedFormat", "periodStart", "periodEnd", "rows"}
    assert set(body["rows"][0]) == {
        "rowNumber", "transactionDate", "amount", "direction", "description", "reference", "runningBalance",
    }


def test_file_too_large(upload: Any) -> None:
    resp = upload(b"a" * (MAX_FILE_BYTES + 1), "big.csv")
    assert resp.status_code == 413
    assert resp.json()["code"] == "FILE_TOO_LARGE"
    assert resp.json()["message"]


def test_file_far_too_large_rejected_by_content_length(upload: Any) -> None:
    resp = upload(b"a" * (MAX_FILE_BYTES + 2 * 1024 * 1024), "big.pdf")
    assert resp.status_code == 413
    assert resp.json()["code"] == "FILE_TOO_LARGE"


def test_exactly_max_size_is_not_413(upload: Any) -> None:
    resp = upload(b"a" * MAX_FILE_BYTES, "big.csv")
    assert resp.status_code == 422  # parsed (no header) rather than rejected for size


@pytest.mark.parametrize(
    ("content", "filename"),
    [
        (os.urandom(4096), "statement.docx"),
        (os.urandom(4096), "statement.bin"),
        (b"\xd0\xcf\x11\xe0\xa1\xb1\x1a\xe1" + b"\x00" * 512, "statement.xls"),
        (b"Just some prose, not a statement.\nNothing tabular here.\n", "notes.txt"),
    ],
)
def test_unsupported_formats(upload: Any, content: bytes, filename: str) -> None:
    resp = upload(content, filename)
    assert resp.status_code == 422
    assert resp.json()["code"] == "UNSUPPORTED_FORMAT"


def test_real_docx_zip_is_unsupported(upload: Any) -> None:
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w") as zf:
        zf.writestr("[Content_Types].xml", "<Types/>")
        zf.writestr("word/document.xml", "<w:document/>")
    resp = upload(buf.getvalue(), "statement.docx")
    assert resp.status_code == 422
    assert resp.json()["code"] == "UNSUPPORTED_FORMAT"


def test_missing_file_field_is_400(client: TestClient) -> None:
    resp = client.post("/parse", data={"password": "x"})
    assert resp.status_code == 400
    assert resp.json()["code"] == "BAD_REQUEST"


def test_token_enforced_when_env_set(upload: Any, monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setenv("PROCESSING_INTERNAL_TOKEN", "s3cret-token")
    resp = upload(SIMPLE_CSV, "s.csv")
    assert resp.status_code == 401
    assert resp.json()["code"] == "UNAUTHORIZED"
    resp = upload(SIMPLE_CSV, "s.csv", headers={"X-Internal-Token": "nope"})
    assert resp.status_code == 401
    assert resp.json()["code"] == "UNAUTHORIZED"
    resp = upload(SIMPLE_CSV, "s.csv", headers={"X-Internal-Token": "s3cret-token"})
    assert resp.status_code == 200


def test_token_checked_before_size(upload: Any, monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setenv("PROCESSING_INTERNAL_TOKEN", "s3cret-token")
    resp = upload(b"a" * (MAX_FILE_BYTES + 1), "big.csv")
    assert resp.status_code == 401


def test_no_token_check_when_env_empty(upload: Any, monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setenv("PROCESSING_INTERNAL_TOKEN", "")
    assert upload(SIMPLE_CSV, "s.csv").status_code == 200


def test_health_does_not_need_token(client: TestClient, monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setenv("PROCESSING_INTERNAL_TOKEN", "s3cret-token")
    assert client.get("/health").status_code == 200


def test_password_and_contents_never_logged(
    upload: Any, caplog: pytest.LogCaptureFixture, capfd: pytest.CaptureFixture[str]
) -> None:
    password = "Pw-NEVER-LOG-7731"
    lines = [["02/10/2026", "UPI/SECRETMERCHANT/1234", "987.65", "12,345.67"]]
    data = encrypt_pdf(text_pdf(lines, [30, 90, 30, 40]), password)
    caplog.set_level(logging.DEBUG)

    assert upload(data, "locked.pdf").json()["code"] == "PASSWORD_REQUIRED"
    assert upload(data, "locked.pdf", password=password + "x").json()["code"] == "WRONG_PASSWORD"
    ok = upload(data, "locked.pdf", password=password)
    assert ok.status_code == 200, ok.text
    assert ok.json()["rows"][0]["amount"] == "987.65"
    assert upload(SIMPLE_CSV, "s.csv", password=password).status_code == 200

    out, err = capfd.readouterr()
    captured = caplog.text + out + err
    assert "parse ok" in captured  # structural logging is happening
    for secret in (password, "SECRETMERCHANT", "SECRETSHOP", "987.65", "12,345.67", "12345.67", "locked.pdf"):
        assert secret not in captured
    for record in caplog.records:
        assert password not in record.getMessage()
        assert password not in str(record.args)
