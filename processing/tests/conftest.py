from __future__ import annotations

from collections.abc import Callable, Iterator
from typing import Any

import pytest
from fastapi.testclient import TestClient

from app.main import app


@pytest.fixture(autouse=True)
def _no_token(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.delenv("PROCESSING_INTERNAL_TOKEN", raising=False)


@pytest.fixture
def client() -> Iterator[TestClient]:
    with TestClient(app) as c:
        yield c


@pytest.fixture
def upload(client: TestClient) -> Callable[..., Any]:
    def _upload(content: bytes, filename: str, password: str | None = None, headers: dict[str, str] | None = None) -> Any:
        data = {"password": password} if password is not None else None
        return client.post("/parse", files={"file": (filename, content)}, data=data, headers=headers or {})

    return _upload
