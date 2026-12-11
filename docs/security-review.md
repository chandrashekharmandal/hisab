# Hisab — Security review (Phase 10)

Date: 2026-11-08. Scope: `backend/`, `processing/`, `infra/`. This is a self-review by the implementing engineer, not
an independent audit, and no penetration test or dependency CVE scan has been run. Dependabot is configured but will
only run once the repo is on GitHub. The mobile app is covered in `mobile/README.md` and the summary at the end.

## What is verified by tests

| Control | Evidence |
|---|---|
| Firebase token validation (issuer, audience, expiry, signature, subject) | `SecurityTest` (6 invalid-token cases → 401) |
| Dev tokens only under the `dev` profile; a dev secret elsewhere stops startup | `JwtDecodersTest` |
| Every resource scoped to its owner; another user's id → 404 | cross-user tests in Account, Category, Transaction, Link, Ingestion (assign + sync), Statement, Budget and Recurring tests |
| Client-sent `userId` / unknown fields rejected | `AccountApiTest.rejectsInvalidAccounts`, `UserApiTest.patchRejectsInvalidInput` |
| Raw SMS body cannot be sent (unknown field → 400); stored payload has no body | `IngestionApiTest.rawSmsBodyIsRejectedAndBatchesAreBounded`, `createsCategorisedTransactionFromParsedSms` |
| Statement password never stored | `StatementApiTest.passwordIsNeverStored`; parser test checks logs |
| Rejected tokens never logged | `SecurityTest.invalidTokenIsRejected` (captured output) |
| Rate limit on ingestion and upload (60/min/user, 429 + Retry-After) | `RateLimiterTest`, `IngestionApiTest.ingestionIsRateLimited` |
| Account deletion removes every user-owned row | `UserApiTest.deleteCascadesToAllFinancialData` |
| No secrets or narrations in logs during a real end-to-end run | grep of both services' logs after the 2026-11-08 E2E run: 0 matches |
| CORS: localhost allowed only under `dev`; other origins 403 | E2E preflight check |

## Design controls

- Only `/actuator/health` is exposed, without details. Error bodies never include stack traces.
- Size limits on input: ingestion batches 1–200 events, sync ≤ 500 operations, per-field `@Size`, uploads ≤ 10 MB
  (Spring) and ≤ 10 MiB (parser).
- Search terms are matched literally (`%` and `_` escaped). Users can't create REGEX merchant rules through the API,
  so there's no ReDoS input path.
- Statement files are never written to disk or object storage, only parsed in memory. File names are reduced to a
  base name with control characters removed.
- The parser requires `X-Internal-Token` (constant-time compare) when configured. The `prod` profile requires the
  token to be set.
- Money uses `NUMERIC`, `BigDecimal` and `Decimal` throughout. There is no float arithmetic on amounts in the backend
  or parser.

## Findings

| # | Severity | Finding | Status |
|---|---|---|---|
| 1 | Medium | The dev sign-in secret is compiled into dev app builds. Anyone with such a build can mint tokens for any user on a backend that accepts that secret. | Mitigated: the backend refuses the secret outside the `dev` profile. Rule: never set `HISAB_DEV_AUTH_SECRET` in production, and never distribute dev builds. |
| 2 | Low | JSON request bodies have no byte limit before parsing. An authenticated user could send a very large body. | Accepted for a single-user deployment. Revisit with an ALB/WAF body-size rule if the app is opened up. |
| 3 | Low | The rate limiter is in memory and per instance. | Accepted: one backend task. Move to a shared store if scaled out. |
| 4 | Low | Backend → parser traffic is plain HTTP inside the VPC. | Accepted. ECS Service Connect TLS can be enabled later. |
| 5 | Low | The parser has no per-request CPU timeout (a hostile 10 MB PDF could take long). | Partly mitigated: 500-page cap, backend read timeout of 60 s. Add a worker timeout if it becomes a problem. |
| 6 | Info | `ingestion_events.parsed_payload`, statement rows and transactions hold financial data (amounts, merchants, narrations). | Needed for the product. Protected by RDS encryption at rest, private networking and per-user scoping. |
| 7 | Info | `common.web.GlobalExceptionHandler` imported statement exception types. | Fixed: it now handles generic `UnprocessableException` (422) and `DependencyUnavailableException` (503) from `common.web`. |

No critical or high findings were open at the end of the review.

## Not done (needs infrastructure or time)

- Dependency CVE scan (OWASP dependency-check, `pip-audit`). Dependabot alerts will cover this once the repo is on
  GitHub.
- Penetration test of the deployed stack, and TLS configuration check (`testssl.sh`) once a domain exists.
- Real Firebase tokens end to end (no Firebase project yet).
