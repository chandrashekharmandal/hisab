# Hisab — Implementation plan

Eleven phases (0–10). Each phase ends with tests run, docs updated, a written report, and a **stop for approval**.
A phase is not done because it compiles. It is done when its acceptance criteria were actually demonstrated.

Decisions taken in Phase 0 (2026-11-08):

- Mobile: **Flutter** (rewrite). The Expo prototype is retired (see below).
- Backend: **Spring Boot + PostgreSQL from Phase 1**, Firebase Auth.
- Statement parsing: Python worker using Postgres as its job queue, not a separate HTTP service.
- Library versions are **checked against current releases at the start of each phase**, not fixed from memory now.

## Environment status (checked 2026-11-08)

| Tool | Status | Needed by |
|---|---|---|
| Flutter 3.47.1 / Dart 3.13.1 | installed | Phase 3 |
| Docker 29.7.2 | installed | Phase 1 |
| Python 3.14.7 | installed (statement libs must support 3.14, otherwise pin 3.13 in a venv) | Phase 6 |
| Node 26 | installed (only the Expo prototype uses it) | — |
| JDK | `brew install openjdk@21` did not complete. Homebrew `openjdk` 26.0.2 (x86_64, Rosetta) is used with `JAVA_HOME` and compiles for Java 21. A native arm64 JDK 21/25 is recommended | Phase 1 ✅ |
| Maven | not needed globally (Maven wrapper `mvnw` is committed) | — |
| **Firebase project** | not yet created | Phase 1 (project ID), Phase 3 (app config via `flutterfire configure`) |
| **Android SDK / Android Studio** | **missing** (`~/Library/Android` empty) | Phase 3 |
| **CocoaPods** | **missing**; also `xcode-select` points at Command Line Tools, so set `DEVELOPER_DIR` or run `sudo xcode-select -s /Applications/Xcode.app` | Phase 3 (iOS) |
| **Physical Android phone with bank SMS** | needed; an emulator can't receive real bank SMS | Phase 5 |
| AWS account, domain | needed | Phase 10 |

## Existing Expo prototype

The repo root currently holds an **uncommitted** Expo SDK 58 app (local SQLite, paste-to-import SMS parser, EMI and
autopay tracking, dashboard). Plan:

1. **Before Phase 1:** commit it as-is and tag `expo-prototype`, so it is preserved in git history.
2. **Phase 1** adds `backend/`, `infra/`. The Expo files stay at the root untouched.
3. **Phase 3** removes the Expo files from the root (`src/`, `app.json`, `package*.json`, `tsconfig.json`,
   `eslint.config.js`, `expo-env.d.ts`, `assets/`, `tests/`) and replaces the Expo-specific `AGENTS.md` with one for
   this monorepo.
4. Carried over: the 12 SMS samples in `tests/parser.test.ts` become Kotlin parser fixtures (Phase 5), with expected
   outputs written as assertions. The default categories become seed data (Phase 2). EMI/autopay concepts become
   `recurring_transactions` (Phase 8).

## Phase 0 — Repository inspection and planning ✅ (approved 2026-11-08)

Deliverables: `README.md`, `docs/architecture.md`, `docs/implementation-plan.md`, `docs/database-design.md`,
`docs/api-design.md`, `docs/phase-checklist.md`. No code written; no existing file deleted.

## Phase 1 — Backend foundation ✅ (approved 2026-11-08)

Built on Spring Boot 4.1.2 (Spring Framework 7, Spring Security 7, Jackson 3, Hibernate 7, Testcontainers 2) and
PostgreSQL 18, the current stable releases per start.spring.io on 2026-11-08.

**Prerequisites:** JDK 21+ installed; Firebase project ID known (a placeholder works for tests).

Tasks
- `backend/` Spring Boot project (Maven wrapper). Dependencies: web, security, oauth2-resource-server, data-jpa,
  validation, actuator, flyway, postgresql. Tests: JUnit 5, Mockito, Testcontainers (postgres).
- `infra/docker-compose.yml` with Postgres; `.env.example`; `dev`, `test`, `prod` profiles.
- `V1__users.sql`.
- Security: Firebase JWT validation (issuer/audience/JWK set), stateless, CORS off by default.
- `GlobalExceptionHandler` → `ProblemDetail`; Bean Validation; JSON logging with request ID; nothing sensitive logged.
- `POST /auth/sync`, `GET/PATCH/DELETE /users/me`.
- `GET /actuator/health` (public). All other actuator endpoints are closed.

Tests: context loads against Testcontainers Postgres. Flyway applies. Health returns `UP`. No token → 401. Expired,
wrong-issuer or wrong-audience token → 401. Valid test token → `/auth/sync` creates the user once (idempotent). A user
can't read or delete another user.

## Phase 2 — Financial accounts and transactions ✅ (approved 2026-11-08)

Moved out to later phases: account balances / card outstanding (Phase 7) and Level-3 "possible duplicate" flagging
(Phase 5). The fingerprint it needs is already stored.

Tasks
- `V2__core_finance.sql` (accounts, card details, categories, merchants, merchant_rules, transactions, links).
- Category and merchant-rule seeding in `/auth/sync`.
- Account CRUD + archive; card details PUT.
- Transaction CRUD, filters, search, sort, pagination; categorize, exclude, link/unlink.
- Ownership checks on every referenced ID; type/direction validation; amount > 0 and ≤ 2 decimals.
- Client-supplied UUID idempotency for creates.

Tests: CRUD round trips. Another user's account/category/transaction → 404. Negative, zero or 3-decimal amounts → 400.
INCOME + DEBIT → 400. Same reference twice on one account and direction → 409. Pagination boundaries. Linking a card
payment sets both legs. Deleting a category nulls its transactions.

## Phase 3 — Flutter foundation ✅ code complete — device runs pending

**Prerequisites:** Android SDK + emulator or device; Xcode selected + CocoaPods (or Flutter's Swift Package Manager
support, verified at the time) for iOS; Firebase apps registered.

Tasks
- Retire the Expo prototype from the root (see above). `mobile/` via `flutter create` with org ID decided then.
- Riverpod, GoRouter (auth-aware redirects), Dio (auth interceptor with token refresh on 401, base URL per flavor),
  Drift (cache + outbox tables), Firebase Auth (Google sign-in + email link), flutter_secure_storage.
- Light and dark theme, typography/spacing tokens, shared widgets (money text, amount input, empty/error/loading
  states).
- Splash, onboarding, login, bottom navigation with 5 tabs, dashboard skeleton reading `/users/me`.

Tests: widget tests for login, onboarding and nav. Dio interceptor unit tests (adds token, refreshes once on 401). App
launches on the Android emulator and iOS simulator, with screenshots in the report. Sign-in → `/auth/sync` → dashboard,
run against the local backend.

## Phase 4 — Transaction management UI ✅ code complete — device runs pending

Tasks: list with infinite scroll, search, filters (date, account, category, merchant, type), sort. Details, add, edit,
delete, categorise ("remember for merchant"), exclude. Accounts list and details. Drift cache with stale-while-revalidate.
Offline create/edit queued in the outbox and synced through `/ingestion/sync`.

Tests: widget tests for list, filters and the form validation. Repository tests with an in-memory Drift DB. Outbox
replay is idempotent. Money parsing never goes through `double`.

## Phase 5 — Android SMS ingestion ✅ code complete — live-SMS test on your phone pending

Tasks
- Kotlin: `SMS_RECEIVED` receiver, runtime permission flow (`RECEIVE_SMS`, `READ_SMS` for user-triggered backfill),
  sender allow-list, financial filter, `TransactionSmsParser` + Axis/HDFC/ICICI/Kotak/SBI/generic parsers, native queue,
  MethodChannel API.
- Dart: drain queue → Drift outbox → `POST /ingestion/events`. `workmanager` periodic flush + flush on resume.
  Permission-denied and revoked states. Ingestion status screen with "assign account" for `NEEDS_ACCOUNT`.
- Backend: `V3__ingestion.sql`; ingestion service (account match by last four + institution, merchant rules,
  categorisation, Level 1–3 dedupe, card-payment leg auto-creation); `/ingestion/*` endpoints; rate limit.

Tests: Kotlin JVM unit tests over a fixture set (the 12 prototype samples plus OTPs, promos, balance alerts and failed
transactions, which must be ignored). Server tests: same event twice → `DUPLICATE`, same reference via SMS + manual → one
transaction, two identical ₹450 purchases without a reference → two transactions with the second flagged, unmatched last
four → `NEEDS_ACCOUNT`. **Manual device test** on the user's phone, documented with dates and results (live SMS,
airplane-mode capture then sync, permission denial).

## Phase 6 — Statement import ✅ (real bank PDF samples pending)

Tasks: `V4__statements.sql`; upload (size/MIME checks, SHA-256 de-dup, storage interface with a local-volume
implementation); Python worker in `processing/` (CSV generic with column mapping; PDF for the user's actual banks,
password support; XLSX); preview, row selection, confirm in one transaction; file deletion; Flutter import screen.

Tests: pytest over **anonymised** sample statements the user provides (never committed with real data). Wrong password
→ clear error. Corrupt file → `FAILED` with a message. Re-uploading the same file → existing import. Statement rows
overlapping SMS transactions → flagged duplicates. Confirm is atomic (failure mid-way leaves no partial import).

## Phase 7 — Credit card management ✅

Tasks: card list/detail screens; outstanding and available credit; statement-cycle and due-date computation (day 31 →
month end); card transaction view; bill-payment detection and linking; in-app due reminders (local notifications).

Tests: outstanding with opening balance + purchases − payments − refunds. Purchase + its bill payment counts as one
expense. Cycle dates across February and year end. Due-date reminder scheduling.

## Phase 8 — Budgets and analytics ✅

Tasks: `V5__budgets_recurring.sql`; budget CRUD + copy month; analytics endpoints; recurring detection (same merchant
and amount ±5%, roughly monthly over 3 occurrences → suggestion); budget alerts at 80% / 100%; dashboard and insights
screens with fl_chart.

Tests: summary for a fixed fixture month covering every transaction type. Refund in the same month vs the next month.
Transfers and card payments excluded. Investments separate. Excluded and pending handling. A transaction at 23:30 IST
on the 31st falls in that month (not the next, as UTC would put it). Chart data equals the API numbers.

## Phase 9 — iOS support and cross-platform validation ⏳ needs devices / Xcode

Tasks: run every shared flow on the iOS simulator (and a physical iPhone if one is available). Confirm no SMS code or
permission strings ship in the iOS build. Check the file picker for statement import on iOS, offline behaviour and
background/foreground transitions. Document platform differences.

Tests: full widget suite on both platforms. A manual test matrix recorded in `docs/testing/cross-platform.md`.

## Phase 10 — Security, deployment, release ⏳ prepared; needs AWS, domain, Firebase

Tasks: security review (authorization on every endpoint, IDOR tests, log scrubbing check, dependency scan); local DB
encryption decision; AWS (compute, RDS with automated encrypted backups and a restore drill, private S3, Secrets
Manager, HTTPS); GitHub Actions (backend tests, Flutter tests, worker tests); Sentry; signed Android release APK for
sideloading; iOS build via TestFlight or a personal-team install.

Acceptance: deployed backend healthy; app on both phones talks to it; backup restore verified; release checklist
complete.

## Risks

| Risk | Impact | Mitigation |
|---|---|---|
| Bank SMS formats vary and change | missed or wrong transactions | sender-specific parsers, fixture tests, `IGNORED`/`FAILED` events visible in the ingestion status screen |
| Google Play SMS permission policy | can't publish on Play | personal sideloaded APK. Revisit the policy declaration before any public release |
| Android background limits / OEM battery killers | delayed sync | capture is in a manifest receiver and persisted immediately. Sync on resume. Battery-optimisation exemption prompt |
| iOS has no SMS access | iPhone relies on imports and manual entry | documented. Ingestion API is source-agnostic for a future Account Aggregator feed |
| Password-protected or scanned PDF statements | parse failures | password field. CSV/XLSX path. OCR is out of scope (scanned PDFs → clear error) |
| Card outstanding drift (interest, fees not in SMS) | wrong balance | opening balance + "reconcile to statement" adjustment entry |
| Firebase dependency | login outage blocks the app | cached data remains readable offline |
| Toolchain gaps on this Mac (JDK, Android SDK, CocoaPods) | blocks Phases 1 and 3 | listed per phase as prerequisites |
| Library versions after the assistant's knowledge | API drift | versions checked against current docs at each phase start |
