# Hisab — Architecture

Personal expense tracker for Android and iOS. Bank, UPI and credit card transactions are captured automatically from
SMS on Android, and by statement import or manual entry on both platforms. A Spring Boot backend backed by PostgreSQL
is the single source of truth.

Status: backend Phases 1–8 implemented; Flutter app and parser service built; deployment prepared (see
[implementation-plan.md](implementation-plan.md) and [phase-checklist.md](phase-checklist.md)).

## 1. System overview

```
 ┌──────────────────────── Flutter app (Android + iOS) ────────────────────────┐
 │  Presentation (screens, widgets)                                            │
 │  Application (Riverpod providers / notifiers)                               │
 │  Domain models · Repositories                                               │
 │  Data sources:  Dio REST client  ·  Drift (SQLite) cache + outbox           │
 │                                                                             │
 │  Android only:  Kotlin SMS module ──MethodChannel──▶ Dart ingestion feature │
 │                 (receiver, sender filter, parsers, native queue)            │
 └──────────────────────────────────────┬──────────────────────────────────────┘
                                        │ HTTPS · Authorization: Bearer <Firebase ID token>
                                        ▼
 ┌──────────────────── Spring Boot modular monolith (/api/v1) ─────────────────┐
 │ auth · user · account · creditcard · category · merchant · transaction      │
 │ budget · analytics · ingestion · statement · notification · common          │
 └───────────────┬──────────────────────────────────────────┬──────────────────┘
                 │ JPA + native SQL                          │ internal HTTP: file + password in, rows out
                 ▼                                           ▼
         ┌──────────────┐                            ┌─────────────────────────┐
         │  PostgreSQL  │                            │ Python statement parser │
         │  (Flyway)    │                            │ FastAPI, stateless      │
         └──────────────┘                            └─────────────────────────┘
 Firebase Auth issues the ID tokens; the backend validates them as JWTs.
```

## 2. Repository layout (target)

```
hisab/
├── backend/        Spring Boot app (Maven wrapper, Java 21+)
├── mobile/         Flutter app; Kotlin SMS module in android/app/src/main/kotlin/…/sms/
├── processing/     Python statement-parsing service (FastAPI, venv)
├── infra/          docker-compose.yml (Postgres, backend, worker), env templates
├── docs/           architecture, plan, database, API, checklist
└── README.md
```

The Expo/React Native prototype currently at the repo root is retired in Phase 3 (see
[implementation-plan.md](implementation-plan.md#existing-expo-prototype)). Its SMS samples and default categories carry
over as fixtures and seed data.

## 3. Backend

One Spring Boot application, one package per module under `com.hisab`. Each module owns its controller, service,
repository, DTOs, entities and validation. Modules call each other through service interfaces, not repositories.

| Module | Owns |
|---|---|
| `common` | error handling (RFC 9457 `ProblemDetail`), security config, clock, money/time utilities |
| `auth` / `user` | Firebase JWT validation, `users` row creation on first sync, profile, account deletion |
| `account` / `creditcard` | financial accounts, card details, outstanding / available credit |
| `category` / `merchant` | per-user categories and merchant rules, merchant normalisation |
| `transaction` | CRUD, filters, pagination, links (transfer / card payment / refund), dedupe |
| `ingestion` | device sources, SMS event intake, account matching, categorisation |
| `statement` | upload, job hand-off to Python worker, preview, confirm |
| `budget` / `analytics` | budgets and all reporting queries (native SQL, computed on read) |
| `notification` | bill-due and budget alerts (computed; push delivery is out of MVP scope) |

**Authentication.** Spring Security OAuth2 Resource Server validates Firebase ID tokens as JWTs:
issuer `https://securetoken.google.com/<project-id>`, audience `<project-id>`, keys from Google's public JWK set. No
service-account key is needed on the server. The user is resolved from `(auth_provider, sub)`; a `userId` in a request
body or query is never trusted. Integration tests sign tokens with a local test key.

**Dev authentication.** Before a Firebase project exists, the `dev` profile can also accept HS256 tokens signed with
`HISAB_DEV_AUTH_SECRET` (issuer and audience `hisab-dev`). If that secret is set under any other profile, the backend
refuses to start.

**Authorization.** Every repository query takes the authenticated `userId`. Fetching another user's row returns 404
(not 403) so IDs cannot be probed.

## 4. Mobile app

Flutter + Riverpod + GoRouter + Dio + Drift + Firebase Auth + fl_chart + flutter_secure_storage.

Feature-first layout: `lib/features/<feature>/{presentation,application,domain,data}`, with shared code in
`lib/core/` (network, database, router, theme) and `lib/shared/` (widgets, models).

**Offline behaviour.** The backend is authoritative; Drift holds a read cache and an **outbox**.

- New records get a client-generated UUID, so a retried POST is idempotent (the server returns the existing row).
- Writes go to the outbox first, show immediately in the UI as "pending sync", and are flushed when online.
- Conflict rule: last write wins on the server, by `updated_at`. One user editing on two phones is acceptable for MVP.

Navigation: bottom bar **Home · Transactions · Cards · Budgets · Insights**; settings, accounts, import and ingestion
status are reached from the profile menu on Home.

## 5. Android SMS ingestion

```
SMS_RECEIVED broadcast ─▶ sender allow-list ─▶ financial-message filter ─▶ bank parser ─▶ normalised event
     │ (no match: dropped in memory, nothing stored)                                         │
     ▼                                                                                        ▼
  READ_SMS backfill (user-triggered, date range)                        native queue (app-private SQLite)
                                                                                              │ drained by Dart
                                                                                              ▼
                                       Drift outbox ─▶ POST /api/v1/ingestion/events (batch) ─▶ server
```

- **Kotlin owns capture.** The receiver runs without the Flutter engine, so capture works while the app is closed. It
  keeps a message only if the sender is on a bank allow-list, it looks financial and it isn't an OTP. Kept messages go
  into an app-private queue.
- **Dart owns parsing and sync.** *(Changed from the blueprint, which put parsing in Kotlin. One Dart parser is
  unit-testable on any machine and is reused by the paste-import screen on iOS.)* It drains the native queue over a
  MethodChannel, parses each message, and posts parsed events in batches. Background flushes use the `workmanager`
  plugin (Android minimum period: 15 minutes) plus a flush on app resume.
- Parsers implement `TransactionSmsParser { supports(sender); parse(sender, body, receivedAt) }`: Axis, HDFC, ICICI,
  Kotak and SBI, plus a generic fallback.
- **Privacy:** the raw SMS body never leaves the device and is never logged. The device sends the parsed fields, the
  sender ID and `event_hash = SHA-256(sender ‖ body ‖ receivedAt)`. The hash lets the server reject a re-sent SMS without
  seeing its text.
- The server re-validates the event, matches it to an account, dedupes it, categorises it and stores it.

**iOS** has no SMS ingestion. It uses manual entry and statement import. The ingestion API does not depend on the
source, so a future Account Aggregator feed plugs in as another `ingestion_sources.source_type`.

## 6. Statement import

1. `POST /statements/upload` (multipart: file, account, optional PDF password). The backend checks the type and size
   and hashes the file. If the same hash was imported before, it returns that import.
2. The backend sends the file and password to the internal parser service (`POST /parse`, outside any DB
   transaction). The service returns rows, or a 422 code such as `WRONG_PASSWORD`.
3. The backend stores the import and its rows, marks probable duplicates against existing transactions (see §7) and
   serves `/preview`. **The file itself is discarded**; only its SHA-256 is kept.
4. The user toggles rows, then calls `/confirm`. The selected rows become transactions in one DB transaction.

*Changed in Phase 6:* the plan was a polling worker that read stored files from a job table. That would have meant
storing the PDF password until the worker ran. A synchronous, stateless call keeps the password in memory for one
request, and it also removes the need for file storage (S3) altogether.

## 7. Financial correctness rules

Every transaction has a **direction** (`DEBIT`/`CREDIT`), a **transaction_type** (what the money *did*) and a
**payment_method** (how it moved). Analytics depend only on type, never on method.

| transaction_type | Meaning | Counts as |
|---|---|---|
| `EXPENSE` | purchase, bill, fee, EMI, subscription | expense |
| `INCOME` | salary, interest, other money received | income |
| `REFUND` | money back for an earlier expense (CREDIT) | **negative expense** in its category |
| `TRANSFER` | between two accounts the user owns (both legs) | excluded |
| `CARD_PAYMENT` | paying a credit card bill (bank DEBIT leg + card CREDIT leg) | excluded |
| `INVESTMENT` | SIP, mutual fund, stocks, gold, FD | investments bucket |
| `ATM_WITHDRAWAL` | cash withdrawn | cash-withdrawn bucket, not expense |

payment_method: `UPI · CARD · NETBANKING · NEFT_IMPS_RTGS · AUTOPAY · ATM · CASH · WALLET · OTHER`.

Rules:

1. Credit card purchase = `EXPENSE` on the card account.
2. Card bill payment = `CARD_PAYMENT` on both legs, linked by `transaction_links`. If only the bank-side SMS arrives,
   the matching card-side CREDIT leg is created automatically when the target card can be identified.
3. Refund = `REFUND` CREDIT, optionally linked to the original. It reduces spend **in the month the refund lands**
   (cash basis). A ₹2,000 purchase and ₹2,000 refund in the same month net to ₹0.
4. Own-account transfers = `TRANSFER` on both legs; excluded from income and expense.
5. Investments are reported separately. `netSavings = income − expenses − investments`.
6. Unclassified credits default to `INCOME`; the user can reclassify them (e.g. a friend repaying a split bill).
7. ATM withdrawals are reported as cash withdrawn. Cash spending is logged manually on the Cash account.
8. Pending transactions (`is_pending`) are shown with a badge and **included** in totals. `is_excluded` removes a
   transaction from all analytics.
9. Months are computed in the user's timezone (`users.timezone`, default `Asia/Kolkata`), not UTC.
10. Money is `NUMERIC(14,2)` in Postgres, `BigDecimal` in Java and a string decimal in JSON (`"450.00"`). Dart parses it
    into integer paise or a decimal type, never `double`.

**Credit card outstanding** = opening outstanding (as of `opening_balance_date`) + card DEBITs since then − card CREDITs
since then. Interest and fees are only included when they show up as transactions. Without an opening balance the
figure is "spend since tracking started", and the UI says so.

**Duplicate detection**

| Level | Rule | Action |
|---|---|---|
| 1 | Same SMS re-sent: unique `(source_id, event_hash)` on `ingestion_events` | reject silently, report `DUPLICATE` |
| 2 | Same bank reference: unique `(account_id, direction, external_transaction_id)` | reject, report `DUPLICATE` |
| 3 | No reference; same account, amount and direction, merchant similar, within ±1 day | **flag** `possible_duplicate_of`, keep both, user resolves |

Level 3 never auto-deletes, because two ₹450 Swiggy orders on the same day are both real. Statement rows use the same
levels against existing SMS/manual transactions. That is the main cross-source case: the SMS arrives first and the
statement a month later.

## 8. Security and privacy

- TLS everywhere; Postgres and storage are private (no public endpoints in production).
- Never stored: full card or account numbers, CVV, PIN, UPI PIN, bank passwords, statement passwords, raw SMS bodies.
  Only last four digits.
- Logs: structured JSON with no SMS text, tokens, amounts or merchant names at INFO. Each request gets an ID.
- Local device: Drift DB in app-private storage; the token and sync keys live in `flutter_secure_storage`. Whether to
  encrypt the Drift DB as well (SQLCipher) is decided in Phase 10.
- Rate limiting on ingestion and upload endpoints. Upload size and MIME checks.
- Account deletion cascades through every user-owned table and deletes stored files.
- Audit trail: `ingestion_events` records where each automatic transaction came from and what happened to it.

## 9. Deployment (Phase 10)

Local: Docker Compose (Postgres; with `--profile app`, also the backend and the parser). Production: ECS Fargate (the
backend behind an HTTPS ALB; the parser reachable only internally), RDS PostgreSQL with encrypted automated backups,
secrets in AWS Secrets Manager and GitHub Actions for CI. No S3 is needed, because statements aren't stored. Details
are in [deployment.md](deployment.md).

## 10. Deliberately postponed

Account Aggregator, AI categorisation, AI assistant, investment portfolio tracking, Kafka, Airflow, microservices,
Kubernetes, multi-currency conversion, push notifications.
