"""Error type mapped 1:1 onto the HTTP error contract."""

from __future__ import annotations


class ParseError(Exception):
    """A client-visible failure. ``message`` must never contain file contents or the password."""

    def __init__(self, code: str, message: str, status_code: int = 422) -> None:
        super().__init__(code)
        self.code = code
        self.message = message
        self.status_code = status_code


def password_required() -> ParseError:
    return ParseError("PASSWORD_REQUIRED", "This PDF is password protected. Please provide the password.")


def wrong_password() -> ParseError:
    return ParseError("WRONG_PASSWORD", "The password provided for this PDF is incorrect.")


def unsupported(message: str = "Unsupported file. Upload a PDF, CSV or XLSX statement.") -> ParseError:
    return ParseError("UNSUPPORTED_FORMAT", message)


def no_transactions(message: str = "No transactions were found in this statement.") -> ParseError:
    return ParseError("NO_TRANSACTIONS_FOUND", message)


def corrupt(message: str = "The file appears to be corrupt or unreadable.") -> ParseError:
    return ParseError("CORRUPT_FILE", message)


def too_large(limit: int) -> ParseError:
    return ParseError("FILE_TOO_LARGE", f"File exceeds the maximum size of {limit // (1024 * 1024)} MB.", 413)
