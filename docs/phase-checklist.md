# Hisab — Phase checklist

Tick an item only when it was demonstrated (test run, or a manual check with date and device). Each phase ends with a
report and an explicit approval before the next starts.

## Phase 0 — Planning
- [x] Repository inspected (Expo prototype uncommitted at root; one commit in history)
- [x] Toolchain inspected (Flutter, Docker, Python present; JDK, Android SDK, CocoaPods missing)
- [x] Stack confirmed with user: Flutter rewrite, backend from the start
- [x] Architecture, database, API, plan and checklist documented
- [x] No existing code overwritten (only `README.md` rewritten)
- [x] **Plan approved by user** (2026-11-08)

## Before Phase 1
- [ ] Expo prototype committed and tagged `expo-prototype`
- [x] JDK available: Homebrew OpenJDK 26.0.2 (x86_64, under Rosetta) compiling with `--release 21`. `openjdk@21` install did not complete; not on PATH, so set `JAVA_HOME`
- [ ] Firebase project created (project ID recorded in `infra/.env`, not committed). Not done yet; tests use a local signing key

## Phase 1 — Backend foundation
- [x] Backend starts with the `dev` profile against Docker Postgres (2026-11-08, manual run, started in 4.8 s)
- [x] Flyway applies `V1` (PostgreSQL 18.6; verified in `flyway_schema_history` and by Hibernate `validate`)
- [x] `/actuator/health` → `UP` (test + curl); other actuator endpoints not exposed
- [x] Missing / malformed / expired / wrong-issuer / wrong-audience / untrusted-key / blank-subject token → 401 (tests)
- [ ] Real Firebase-issued token accepted. **Blocked**: no Firebase project yet
- [x] `/auth/sync` idempotent incl. 8 concurrent first syncs → 1 row; `/users/me` GET/PATCH/DELETE
- [x] Delete removes only the caller (cascade to child tables is tested again in Phase 2 when they exist)
- [x] Errors use `ProblemDetail` (`application/problem+json`, field `errors[]` on validation)
- [x] Rejected tokens never appear in log output (test with captured output)
- [x] Integration tests pass: 26 / 26 (Testcontainers, `./mvnw test`)
- [x] **Approved** (2026-11-08)

## Phase 2 — Accounts and transactions
- [x] Accounts create / read / update / archive / reactivate (`AccountApiTest`)
- [x] Credit card details PUT (+ POST alias), rejected on non-card accounts
- [x] 21 categories and ~26 merchants seeded on first sync, exactly once
- [x] Transactions CRUD + filters + search + sort + pagination (`TransactionApiTest`, `TransactionListTest`)
- [x] Ownership enforced on every referenced ID (cross-user → 404)
- [x] Invalid amounts and type/direction/category combinations rejected
- [x] Duplicate reference → 409; client UUID retry → existing row; identical purchases without reference both kept
- [x] Link / unlink for transfers, card payments, refunds; legs updated atomically (`TransactionLinkTest`)
- [x] Card purchase + bill payment = one expense; full refund nets spend to 0 (tests)
- [x] User deletion cascades to all financial tables, other users untouched
- [x] API tests pass: 72 / 72 (`./mvnw test`, 2026-11-08); V2 applied to the dev database
- [x] **Approved** (2026-11-08, "implement other phases")

## Phase 3 — Flutter foundation
- [x] `mobile/` Flutter app: Riverpod, GoRouter, Dio, Drift, secure storage, light and dark theme
- [x] Dev sign-in (HS256, matches backend) and Firebase email sign-in (no crash when not configured)
- [x] Navigation: 5 tabs + profile menu; all screens from the plan implemented
- [x] `flutter analyze`: no issues; `flutter test`: 92/92 (re-run independently 2026-11-08)
- [x] `flutter build web` and `flutter build apk --debug` succeed (agent-reported)
- [ ] Expo prototype removed from the repo root (**waiting on your OK to commit/tag it first**)
- [ ] App runs on an Android emulator or device (none available)
- [ ] App runs on the iOS simulator (Xcode incomplete, CocoaPods missing)
- [ ] Real sign-in → `/auth/sync` → dashboard against the backend (not run from the app yet)
- [ ] **Approved**

## Phase 4 — Transaction UI
- [x] List with infinite scroll, search, filters, duplicate badge; detail, add/edit, categorise + remember, exclude, links, resolve duplicate
- [x] Drift cache + offline outbox replayed via `/ingestion/sync` (outbox tests on in-memory DB)
- [x] Widget tests: list, form validation; unit tests: money, interceptor, validation rules
- [x] App JSON keys cross-checked against backend DTOs (one mismatch found and fixed in the backend)
- [ ] Verified on a device
- [ ] **Approved**

## Phase 5 — Android SMS ingestion
Backend (done, `IngestionApiTest`, `OutboxSyncApiTest`, `DuplicateResolutionTest`):
- [x] `/ingestion/events`: account match by last four + institution, merchant categorisation, per-event isolation
- [x] Same SMS twice (event hash) → `DUPLICATE`; same bank reference → `DUPLICATE`
- [x] Identical purchases without reference both kept, second flagged; resolve-duplicate endpoint
- [x] Unmatched account → `NEEDS_ACCOUNT` → assign from the app
- [x] Invalid parsed values → `IGNORED` with error code, rest of batch still processed
- [x] Card bill payment SMS creates or reuses the card-side credit and links it
- [x] Raw SMS body rejected by the API (unknown field); not stored
- [x] Offline outbox replay (`/ingestion/sync`) with per-operation results
- [x] Rate limit 60/min/user
Mobile (see Phase 3/4 notes for verification status):
- [x] Dart parser fixtures pass: 37 tests (12 prototype samples, 13 must-ignore, card payment, ATM, refund, salary)
- [x] Kotlin capture (allow-list, OTP filter, app-private queue, MethodChannel) compiles into the debug APK
- [ ] Live bank SMS on the user's phone creates a transaction (**needs a physical Android phone**)
- [ ] Captured offline → synced when online (device test)
- [ ] Permission denied / revoked handled (device test)
- [ ] **Approved**

## Phase 6 — Statement import
- [x] Parser service: CSV, XLSX, text and table PDFs, password PDFs (94 pytest tests, uvicorn and Docker smoke run)
- [x] Upload → preview (duplicates pre-deselected) → select → confirm, atomic (`StatementApiTest`)
- [x] Same file twice → existing import; file never stored; password never stored
- [x] 422 codes for `PASSWORD_REQUIRED`, `WRONG_PASSWORD`, `UNSUPPORTED_FORMAT`, `NO_TRANSACTIONS_FOUND`, `CORRUPT_FILE`; 503 when the parser is down
- [x] Real end-to-end: backend + parser + Postgres, Indian-format CSV imported and categorised (2026-11-08)
- [ ] PDF statements from the user's actual banks (**needs anonymised real samples**)
- [ ] Mobile import screen verified on a device
- [ ] **Approved**

## Phase 7 — Credit cards
- [x] `currentBalance` on accounts (opening balance + flows since its date) (`FinancialReportsTest`)
- [x] `/credit-cards`: outstanding, available credit, utilisation, cycle dates, cycle spend
- [x] Purchase + bill payment = one expense; refunds reduce outstanding and spend
- [x] Statement/due dates across month ends, Feb, year end (`BillingCycleTest`)
- [x] Card dues in `/analytics/upcoming-payments`
- [ ] Due reminders as local notifications on the phone (device test)
- [ ] **Approved**

## Phase 8 — Budgets and analytics
- [x] Summary, category breakdown, trend, cash flow, net savings correct for a fixture month covering every type
- [x] Transfers / card payments excluded; investments and cash separate; excluded rows ignored
- [x] Timezone month boundary (23:30 IST on the last day stays in that month)
- [x] Budgets with spent / remaining / % / OK-WARN-OVER, copy month; category with budgets can't be deleted
- [x] Recurring payments CRUD, mark-paid with instalments, suggestions
- [ ] Charts in the app match API numbers (mobile)
- [ ] **Approved**

## Phase 9 — Cross-platform
- [x] No SMS code path on iOS / web (platform guards); paste-import works everywhere
- [ ] All shared flows verified on Android and iOS (**needs devices / emulator / Xcode**)
- [ ] Offline and lifecycle behaviour verified on a device
- [ ] **Approved**

## Phase 10 — Security and release
- [x] Security self-review with tests per control ([security-review.md](security-review.md)); no critical/high open
- [x] Backend and parser Docker images build; full stack runs in compose (`--profile app`)
- [x] `prod` profile fails fast on missing secrets; refuses dev auth secret
- [x] CI workflow + Dependabot written (not yet run — repo not on GitHub)
- [x] Deployment, backup/restore and release steps documented ([deployment.md](deployment.md))
- [ ] Backend deployed with HTTPS (**needs AWS account + domain**)
- [ ] RDS backups enabled and a restore tested
- [ ] Sentry receiving errors
- [ ] Signed Android build installed; iOS build installed
- [ ] **Approved**
