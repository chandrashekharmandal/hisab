"""Hisab statement-parsing service (internal, stateless).

The uploaded file is held in memory only for the duration of the request. Nothing about
the file contents, the parsed rows or the password is ever logged -- only structural
information (detected format, row count, size, duration, error code).
"""

from __future__ import annotations

import hmac
import logging
import os
import time
from collections.abc import Awaitable, Callable
from typing import Any

from fastapi import FastAPI, Request
from fastapi.responses import JSONResponse
from starlette.concurrency import run_in_threadpool
from starlette.datastructures import UploadFile
from starlette.formparsers import MultiPartException, MultiPartParser

from app.errors import ParseError, too_large
from app.parsers.dispatch import parse_statement

MAX_FILE_BYTES = 10 * 1024 * 1024
# Multipart framing + the optional password field on top of the file itself.
MAX_REQUEST_BYTES = MAX_FILE_BYTES + 256 * 1024
TOKEN_ENV = "PROCESSING_INTERNAL_TOKEN"

# Keep uploads in memory: Starlette would otherwise spill parts >1 MB to a temp file on disk.
MultiPartParser.spool_max_size = MAX_REQUEST_BYTES

logger = logging.getLogger("hisab.processing")
if not logger.handlers:
    _handler = logging.StreamHandler()
    _handler.setFormatter(logging.Formatter("%(asctime)s %(levelname)s %(name)s %(message)s"))
    logger.addHandler(_handler)
logger.setLevel(logging.INFO)

app = FastAPI(title="Hisab statement processing", version="1.0.0")


class _BodyTooLarge(Exception):
    pass


def _error(code: str, message: str, status_code: int) -> JSONResponse:
    return JSONResponse(status_code=status_code, content={"code": code, "message": message})


@app.exception_handler(ParseError)
async def _parse_error_handler(_: Request, exc: ParseError) -> JSONResponse:
    return _error(exc.code, exc.message, exc.status_code)


@app.get("/health")
async def health() -> dict[str, str]:
    return {"status": "ok"}


def _check_token(request: Request) -> None:
    expected = os.environ.get(TOKEN_ENV, "")
    if not expected:
        return  # dev mode: no token configured
    provided = request.headers.get("x-internal-token", "")
    if not hmac.compare_digest(provided.encode("utf-8"), expected.encode("utf-8")):
        raise ParseError("UNAUTHORIZED", "Missing or invalid internal token.", 401)


def _limited(request: Request) -> Request:
    """Wrap the request so a body larger than MAX_REQUEST_BYTES aborts early (covers chunked uploads)."""
    received = 0
    upstream: Callable[[], Awaitable[Any]] = request.receive

    async def receive() -> Any:
        nonlocal received
        message = await upstream()
        if message.get("type") == "http.request":
            received += len(message.get("body", b""))
            if received > MAX_REQUEST_BYTES:
                raise _BodyTooLarge
        return message

    return Request(request.scope, receive)


@app.post("/parse")
async def parse(request: Request) -> JSONResponse:
    started = time.perf_counter()
    size = 0
    try:
        _check_token(request)
        content_length = request.headers.get("content-length", "")
        if content_length.isdigit() and int(content_length) > MAX_REQUEST_BYTES:
            raise too_large(MAX_FILE_BYTES)

        try:
            async with _limited(request).form(max_files=1, max_fields=10) as form:
                upload = form.get("file")
                if not isinstance(upload, UploadFile):
                    raise ParseError("BAD_REQUEST", "Multipart field 'file' is required.", 400)
                password_field = form.get("password")
                password = password_field if isinstance(password_field, str) and password_field != "" else None
                filename = upload.filename
                data = await upload.read(MAX_FILE_BYTES + 1)
        except _BodyTooLarge:
            raise too_large(MAX_FILE_BYTES) from None
        except MultiPartException:
            raise ParseError("BAD_REQUEST", "Malformed multipart request.", 400) from None

        size = len(data)
        if size > MAX_FILE_BYTES:
            raise too_large(MAX_FILE_BYTES)

        result = await run_in_threadpool(parse_statement, data, filename, password)
        logger.info(
            "parse ok format=%s rows=%d bytes=%d duration_ms=%d",
            result.detected_format, len(result.rows), size, (time.perf_counter() - started) * 1000,
        )
        return JSONResponse(status_code=200, content=result.to_json())
    except ParseError as exc:
        logger.info(
            "parse failed code=%s status=%d bytes=%d duration_ms=%d",
            exc.code, exc.status_code, size, (time.perf_counter() - started) * 1000,
        )
        return _error(exc.code, exc.message, exc.status_code)
    except Exception as exc:  # noqa: BLE001 - never let a traceback (which may echo content) escape
        logger.error(
            "parse error type=%s bytes=%d duration_ms=%d",
            type(exc).__name__, size, (time.perf_counter() - started) * 1000,
        )
        return _error("INTERNAL_ERROR", "Unexpected error while parsing the statement.", 500)
