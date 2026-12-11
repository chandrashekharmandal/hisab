# Hisab processing service

Internal, stateless FastAPI service that parses one bank / credit-card statement
(PDF, CSV or XLSX) into transaction rows. The Spring Boot backend calls it
synchronously over the internal network on port **8090**.

- The upload is held in memory for the request only and is never written to disk (Starlette's
  multipart spool threshold is raised above the upload limit).
- Logs carry only structural data: detected format, row count, byte size, duration and error
  code. They never include the password, filename, descriptions or amounts. pdfminer/pdfplumber
  loggers are clamped to ERROR.
- Money is `decimal.Decimal` end to end. The only float ever seen is an XLSX numeric cell
  (the file format stores doubles); it is converted with `Decimal(repr(x))` and never used
  in arithmetic.

## Setup

Requires Python 3.14 (verified on 3.14.7 locally and 3.14.10 in `python:3.14-slim`).

```bash
cd processing
python3 -m venv .venv
.venv/bin/pip install --prefer-binary -r requirements-dev.txt   # runtime + test deps
# runtime only: .venv/bin/pip install --prefer-binary -r requirements.txt
```

Dependencies are pinned in `requirements.txt` (runtime) and `requirements-dev.txt`
(adds pytest, httpx, fpdf2, pypdf). `cryptography` (pulled in by pdfminer.six) is pinned to
48.0.1 because 50.x has no macOS x86_64 wheel and would otherwise need a Rust toolchain.
Use `--prefer-binary`.

## Run

```bash
.venv/bin/uvicorn app.main:app --port 8090
# with the internal token enforced:
PROCESSING_INTERNAL_TOKEN=change-me .venv/bin/uvicorn app.main:app --port 8090
```

Docker:

```bash
docker build -t hisab-processing .
docker run --rm -p 8090:8090 -e PROCESSING_INTERNAL_TOKEN=change-me hisab-processing
```

The container runs as non-root uid 10001 and has a `/health` HEALTHCHECK.

## Test

```bash
.venv/bin/python -m pytest          # or -v
```

All fixtures are synthetic and built inside the tests: CSV strings, XLSX via openpyxl,
PDFs via fpdf2, encrypted with pypdf.

## Contract

### `GET /health`
`200 {"status": "ok"}`. No token is needed.

### `POST /parse`
Multipart form: `file` (required), `password` (optional). Header `X-Internal-Token` must equal
`PROCESSING_INTERNAL_TOKEN` (compared in constant time) when that env var is set and
non-empty. When it is unset, nothing is checked (dev mode).

The token is checked before the body is read.

Success `200`:

```json
{"detectedFormat": "CSV_GENERIC", "periodStart": "2026-10-01", "periodEnd": "2026-10-31",
 "rows": [{"rowNumber": 1, "transactionDate": "2026-10-02", "amount": "450.00", "direction": "DEBIT",
           "description": "UPI/SWIGGY/...", "reference": "629812345678", "runningBalance": "12000.50"}]}
```

- `amount`: a positive decimal string with exactly 2 places. `direction`: `DEBIT` or `CREDIT`.
- `runningBalance`: 2-place string or null. It can be negative for an overdrawn balance
  (`-` or a `Dr` suffix). `reference`: string or null. `description`: string, which can be empty.
- `rowNumber`: 1-based, in chronological statement order. If a statement is newest-first
  (first date after last date), it is reversed. Rows are never re-sorted, so same-day order
  is kept.
- `periodStart` / `periodEnd`: the earliest and latest transaction dates.
- `detectedFormat`: `CSV_GENERIC`, `XLSX_GENERIC`, `PDF_TABLE` or `PDF_TEXT`.

Errors are `{"code": "...", "message": "..."}`:

| Status | code | When |
|---|---|---|
| 401 | `UNAUTHORIZED` | token configured and header missing or wrong |
| 413 | `FILE_TOO_LARGE` | file > 10 MiB (10*1024*1024 bytes); also when the request body exceeds 10 MiB + 256 KiB |
| 422 | `PASSWORD_REQUIRED` | encrypted PDF, no (or empty) password |
| 422 | `WRONG_PASSWORD` | encrypted PDF, password incorrect |
| 422 | `UNSUPPORTED_FORMAT` | neither the extension nor the content is PDF/CSV/XLSX (e.g. docx, legacy xls, random binary), or no transaction header / layout recognised |
| 422 | `NO_TRANSACTIONS_FOUND` | layout recognised but zero transaction rows |
| 422 | `CORRUPT_FILE` | `.pdf`/`.xlsx`/`.csv` that cannot be opened/read as such |
| 400 | `BAD_REQUEST` | no `file` part / malformed multipart (not in the original contract) |
| 500 | `INTERNAL_ERROR` | unexpected bug (only the exception type is logged) |

## How parsing works

`app/parsers/dispatch.py` sniffs the format from content first: `%PDF-` means PDF, and a ZIP
containing `xl/` means XLSX. Otherwise it falls back to the extension, and text content is
treated as CSV.

- **Tabular (CSV / XLSX / PDF tables)**, in `tabular.py`. The service looks for a header row
  in the first 30 rows using the column synonyms in `SYNONYMS`. Matching ignores case,
  spaces, punctuation and suffixes like `(INR)`. A header needs a date column plus a
  debit, credit or amount column. Transaction date is preferred over value date.
  - Junk rows before the first transaction are skipped. This covers asterisk separator
    lines, opening-balance rows with no amount, and repeated headers.
  - After transactions start, the first non-blank row without a parseable date ends the
    table (footer or summary).
  - For PDF tables only, rows with an empty date and only a narration are appended to the
    previous description.
  - CSV delimiters tried: `,` then tab, `;`, `|`. Encodings tried: UTF-8 (BOM ok), UTF-16
    with BOM, cp1252, latin-1.
- **Direction**, in order of precedence:
  1. Debit/credit column, or a `Dr/Cr` / `Type` indicator column.
  2. `Dr`/`Cr` suffix or prefix on the amount.
  3. A `-` sign or `(…)` means debit; `+` means credit.
  4. Running-balance delta from the previous row (or from an opening-balance line).
  5. The file's sign convention: if any amount in the file was negative, unsigned amounts
     are credits. Otherwise unsigned amounts are debits (credit-card style: plain means
     spend, `Cr` means credit).
- **PDF** via pdfplumber. Ruled tables go through the tabular mapper first, and tables that
  continue across pages reuse the header. Otherwise the service falls back to text lines:
  a line must start with a date (an optional value date can follow) and end with 1-3
  amounts that have exactly 2 decimals.
  - 1 amount: the amount.
  - 2 amounts: amount and balance.
  - 3 amounts: withdrawal, deposit and balance.

  Encryption errors are classified from the `PdfminerException` that wraps pdfminer's
  `PDFPasswordIncorrect`. Any other open/extract failure is `CORRUPT_FILE`.
- Dates are always day-first: `dd/mm/yy`, `dd/mm/yyyy`, `dd-mm-yy(yy)`, `dd.mm.yyyy`,
  `dd-Mon-yy(yy)`, `dd Mon yyyy`, `yyyy-mm-dd`. A trailing time is allowed. Datetime cells
  from XLSX are used as-is.

## Known limitations

- **No real bank samples were used.** Every layout is synthetic, approximating HDFC/SBI/ICICI
  CSV exports and generic text, table and credit-card PDFs. Real bank PDF layouts are
  unverified, especially ones with multi-line narrations in text mode, unruled tables or
  two-column page layouts. Expect to add synonyms and heuristics once real samples arrive.
- Text-mode PDFs: an unmarked amount on the **first** row, with no opening balance and no
  `Dr`/`Cr` marker, defaults to DEBIT. Later rows are resolved from the balance delta when a
  balance column exists. Amounts must have 2 decimals. Text lines carry no `reference`.
- Card statements that show refunds as negative numbers with plain positive spends are read
  as bank convention (negative means debit). That is wrong for those cards, unless they use a
  `Cr` marker instead, which most Indian card statements do.
- Rows with non-zero values in both the debit and credit columns are skipped as ambiguous.
- Scanned (image-only) PDFs return `NO_TRANSACTIONS_FOUND`. There is no OCR.
- Legacy `.xls` is unsupported. Excel serial-number dates stored as plain numbers are not
  recognised. Only date-formatted cells or date strings are.
- Dates without a year (`02 Oct`) are not parsed.
- Resource limits: 10 MiB upload and at most 500 PDF pages. There is no per-request CPU
  timeout, and XLSX decompression is bounded only by openpyxl. Run behind the backend only.
- The FastAPI TestClient prints a `StarletteDeprecationWarning` recommending `httpx2` over
  `httpx`. It is harmless, and the brief asked for httpx.
