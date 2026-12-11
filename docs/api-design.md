# Hisab — REST API design

Base path `/api/v1`. All endpoints except `GET /actuator/health` need `Authorization: Bearer <token>`: a Firebase ID
token, or a dev token (see [Dev authentication](#dev-authentication)). The user is always derived from the token. Any
`userId` sent by a client is ignored.

## Conventions

| Topic | Rule |
|---|---|
| JSON | camelCase; unknown fields rejected on writes (`400`) |
| Money | **string decimals** with 2 places: `"amount": "450.00"`. Requests may send a string or a JSON number |
| Instants | ISO 8601 with offset; responses use the user's timezone: `"2026-11-08T14:30:00+05:30"` |
| Dates / months | `YYYY-MM-DD` / `YYYY-MM`, interpreted in the user's timezone (`users.timezone`, default `Asia/Kolkata`) |
| IDs | UUID. `POST` creates of accounts and transactions accept an optional client `id`. Re-sending the same `id` returns `200` with the existing resource instead of `201` |
| Partial update | `PATCH` with only the fields to change |
| Pagination | `?page=0&size=20` (sizes above 100 are capped). Response: `{content, page, size, totalElements, totalPages}` |
| Errors | RFC 9457 `application/problem+json`: `{type, title, status, detail, instance, errors?: [{field, message}], code?}` |
| Not owned | another user's resource → `404`, never `403` |
| Not registered | a valid token whose user never called `/auth/sync` → `404` on every other endpoint |
| Rate limits | `/ingestion/*` and `/statements/upload`: 60 requests per minute per user → `429` with `Retry-After` |

Status codes: `200` read/update · `201` create · `204` delete · `400` validation · `401` bad/missing token · `404` ·
`409` conflict · `413` file too large · `422` unparseable statement · `429` · `503` parser unavailable.

## Dev authentication

For local development before a Firebase project exists. The backend accepts HS256 tokens **only** when the `dev`
profile is active **and** `HISAB_DEV_AUTH_SECRET` (≥ 32 characters) is set. If the secret is set under any other
profile, the backend refuses to start.

Dev token claims: `iss = "hisab-dev"`, `aud = "hisab-dev"`, `sub` (any stable id, e.g. `dev-user`), `iat`, `exp`, and
optionally `email` and `name`. The token is signed with HMAC-SHA256 using the secret's UTF-8 bytes. The mobile app
creates these when built with `--dart-define=HISAB_DEV_AUTH_SECRET=…`.

## Auth and profile

| Method | Path | Notes |
|---|---|---|
| POST | `/auth/sync` | `201` on first call (creates user, seeds categories and merchant rules). After that, `200`, and `email` is refreshed from the token |
| GET | `/users/me` | `{id, email, displayName, timezone, defaultCurrency, createdAt}` |
| PATCH | `/users/me` | `displayName`, `timezone` (IANA region id) |
| DELETE | `/users/me` | deletes all data. Firebase account deletion is done by the app |

## Accounts and credit cards

| Method | Path | Notes |
|---|---|---|
| GET | `/accounts` | `?includeArchived=false` |
| POST | `/accounts` | `{id?, accountName, institution?, accountType, lastFour?, currency?, openingBalance?, openingBalanceDate?}` |
| GET | `/accounts/{id}` | |
| PATCH | `/accounts/{id}` | `accountName`, `institution`, `lastFour` (`""` clears), `openingBalance`, `openingBalanceDate`, `isActive`. `accountType` is fixed |
| DELETE | `/accounts/{id}` | archives (`isActive=false`) |
| PUT | `/accounts/{id}/credit-card-details` | `{cardNetwork?, creditLimit?, statementDay?, paymentDueDay?, annualFee?}` (full replace). POST is an alias |
| GET | `/credit-cards` | card summaries (below) |

`accountType` ∈ `BANK_ACCOUNT · CREDIT_CARD · CASH · WALLET`.

Account response:

```json
{ "id": "…", "accountName": "Axis Neo", "institution": "Axis Bank", "accountType": "CREDIT_CARD",
  "lastFour": "9876", "currency": "INR", "openingBalance": "12450.00", "openingBalanceDate": "2026-11-01",
  "currentBalance": "14450.00", "isActive": true,
  "creditCard": { "cardNetwork": "VISA", "creditLimit": "150000.00", "statementDay": 18, "paymentDueDay": 7,
                  "annualFee": "500.00" },
  "createdAt": "…" }
```

`currentBalance` counts every transaction on the account on or after `openingBalanceDate` (or all of them if no date
is set), including pending and excluded ones:

- Bank, cash or wallet account: what you hold. `openingBalance + credits − debits`.
- Credit card: what you owe. `openingBalance + debits − credits`.

Credit card summary (`GET /credit-cards`, active cards only):

```json
{ "accountId": "…", "accountName": "Axis Neo", "institution": "Axis Bank", "lastFour": "9876",
  "cardNetwork": "VISA", "creditLimit": "150000.00", "outstanding": "14450.00", "availableCredit": "135550.00",
  "utilizationPercent": "9.63", "statementDay": 18, "paymentDueDay": 7,
  "lastStatementDate": "2026-10-18", "nextStatementDate": "2026-11-18", "nextDueDate": "2026-12-07",
  "currentCycleSpend": "3200.00" }
```

Without card details the date, limit and utilisation fields are `null`. Statement day 31 means the last day of shorter
months. The due date is the first `paymentDueDay` after the statement date. `currentCycleSpend` is EXPENSE minus
REFUND on the card since the day after `lastStatementDate`.

## Merchants (apps and shops)

| Method | Path | Notes |
|---|---|---|
| GET | `/merchants` | the apps/shops Hisab recognises for the caller, by name: `[{id, name, categoryId, categoryName, categoryColor}]`. About 45 built-in ones (Amazon, Flipkart, Myntra, Ajio, Swiggy, Zomato, Zepto, Blinkit, …) plus the user's own |
| POST | `/merchants` | `{name, categoryId?, keyword?}` → `201`. Adds a CONTAINS rule on `keyword` (default: the name, normalised) at user priority, so new transactions whose merchant text contains it are recognised. Same name again → `409` |

Built-in merchants added in later releases are given to existing users on backend startup (matched by name).

## UPI apps

The UPI apps the user pays with (Google Pay, PhonePe, …), each optionally linked to the bank account (or RuPay credit
card) it debits. Transactions paid by UPI can carry the app's id (`upiAppId`).

| Method | Path | Notes |
|---|---|---|
| GET | `/upi-apps` | all of the caller's apps, oldest first |
| POST | `/upi-apps` | `{id?, provider, displayName?, upiId?, linkedAccountId?}` → `201`. Same `id` again → `200` |
| GET | `/upi-apps/{id}` | |
| PATCH | `/upi-apps/{id}` | omitted fields unchanged; `""` clears `upiId` / `linkedAccountId` and resets `displayName` |
| DELETE | `/upi-apps/{id}` | `204`. Tagged transactions keep `paymentMethod=UPI` and lose `upiAppId` |

- `provider` ∈ `GOOGLE_PAY · PHONEPE · PAYTM · BHIM · AMAZON_PAY · CRED · WHATSAPP_PAY · MOBIKWIK · SUPER_MONEY · NAVI ·
  POP · OTHER`. `displayName` defaults to the provider's name (`OTHER` → "UPI app").
- `upiId` looks like `name@handle` (case-insensitive, stored lower-case) and is unique per user (`409` otherwise).
- `linkedAccountId` must be one of the caller's active `BANK_ACCOUNT` or `CREDIT_CARD` accounts (`400` for cash or
  wallets, `404` for another user's).

```json
{
  "id": "…", "provider": "GOOGLE_PAY", "displayName": "Google Pay", "upiId": "asha@okhdfcbank",
  "linkedAccount": { "id": "…", "name": "HDFC Savings", "institution": "HDFC Bank", "lastFour": "1234" },
  "spentThisMonth": "3250.00", "transactionsThisMonth": 14, "createdAt": "…"
}
```

`spentThisMonth` is the sum of non-excluded EXPENSE debits tagged with the app in the user's current calendar month;
`transactionsThisMonth` counts all tagged, non-excluded transactions in that month.

## Transactions

| Method | Path | Notes |
|---|---|---|
| GET | `/transactions` | filters below |
| POST | `/transactions` | manual entry (`source=MANUAL`) |
| GET | `/transactions/{id}` | |
| PATCH | `/transactions/{id}` | |
| DELETE | `/transactions/{id}` | hard delete. An SMS ingestion event stays, so the transaction is not re-imported |
| POST | `/transactions/{id}/categorize` | `{categoryId, rememberForMerchant?}`. `categoryId: null` uncategorises. Remembering adds a user rule (priority 10) that overrides the built-in one for that merchant |
| POST | `/transactions/{id}/exclude` | `{excluded: bool}` |
| POST | `/transactions/{id}/link` | `{otherTransactionId, linkType}` → `201 {id, linkType, fromTransactionId, toTransactionId}` |
| DELETE | `/transactions/{id}/link/{linkId}` | |
| POST | `/transactions/{id}/resolve-duplicate` | `{keep: "BOTH" \| "THIS" \| "OTHER"}`. `BOTH` clears the flag; `THIS` deletes the flagged original; `OTHER` deletes this one |

Create body: `{id?, accountId, amount, direction, transactionType, paymentMethod?, categoryId?, merchantName?,
description?, transactionAt, externalTransactionId?, isPending?, upiAppId?}`.

`upiAppId` (one of the caller's UPI apps) implies `paymentMethod=UPI` when no method is sent; any other method with a
`upiAppId` is `400`. On PATCH, `upiAppId: ""` removes the tag, and changing `paymentMethod` away from UPI removes it too.

- `direction` ∈ `DEBIT · CREDIT`.
- `transactionType` ∈ `EXPENSE · INCOME · REFUND · TRANSFER · CARD_PAYMENT · INVESTMENT · ATM_WITHDRAWAL`.
- `paymentMethod` ∈ `UPI · CARD · NETBANKING · NEFT_IMPS_RTGS · AUTOPAY · ATM · CASH · WALLET · OTHER`.

`GET /transactions` query: `from`, `to` (dates, inclusive, user's timezone), `accountId`, `upiAppId`, `merchantId`, `categoryId`, `type`,
`direction`, `merchant` (contains, case-insensitive), `q` (searches merchant and description; `%` and `_` are literal),
`pending`, `excluded`, `possibleDuplicate` (true → only flagged ones), `sort=transactionAt|amount[,asc|desc]` (default
`transactionAt,desc`), `page`, `size`.

```json
{
  "content": [{
    "id": "c2f07f6b-6e4f-4e23-a73d-c9c08e1e36d1",
    "accountId": "…", "accountName": "Axis Savings",
    "amount": "450.00", "currency": "INR", "direction": "DEBIT", "transactionType": "EXPENSE", "paymentMethod": "UPI",
    "upiAppId": "…", "upiAppName": "Google Pay",
    "merchantName": "Swiggy", "merchantId": "…", "category": { "id": "…", "name": "Food & Dining" },
    "description": null, "transactionAt": "2026-11-08T14:30:00+05:30", "source": "SMS",
    "externalTransactionId": "123456789012", "isPending": false, "isExcluded": false,
    "possibleDuplicateOf": null,
    "links": [{ "id": "…", "linkType": "REFUND", "otherTransactionId": "…", "role": "FROM" }],
    "createdAt": "…", "updatedAt": "…"
  }],
  "page": 0, "size": 20, "totalElements": 1, "totalPages": 1
}
```

Create and update rules:

- The type must fit the direction: `EXPENSE`, `INVESTMENT`, `ATM_WITHDRAWAL` are DEBITs; `INCOME`, `REFUND` are
  CREDITs; `TRANSFER`, `CARD_PAYMENT` can be either.
- The category type must fit the transaction type: EXPENSE and REFUND → EXPENSE categories, INCOME → INCOME,
  INVESTMENT → INVESTMENT, TRANSFER / CARD_PAYMENT / ATM_WITHDRAWAL → TRANSFER.
- Without `categoryId`, the matching merchant rule's category is used when it fits.
- `transactionAt` may be at most one day in the future. Archived accounts can't receive new transactions.
- The same `externalTransactionId` on the same account and direction → `409`.
- **Possible duplicates:** a new transaction is flagged with `possibleDuplicateOf` when another one on the same
  account has the same amount and direction, is within a day of it, and has a similar merchant, and the two don't
  carry different references. Both are kept.
- `PATCH` changes only the fields sent; `""` clears `merchantName`, `description` or `externalTransactionId`. A
  linked transaction can't change account, amount, direction or type (`409`, unlink first).

Link rules:

| linkType | Legs | Effect |
|---|---|---|
| `TRANSFER` | one DEBIT + one CREDIT, different accounts, same amount and currency | both legs → `TRANSFER`, category "Transfers" |
| `CARD_PAYMENT` | as above; the CREDIT leg on a `CREDIT_CARD` account, the DEBIT leg not | both legs → `CARD_PAYMENT`, category "Card Payments" |
| `REFUND` | an `EXPENSE` DEBIT + a CREDIT; total refunds ≤ the purchase | CREDIT leg → `REFUND`, category copied from the purchase |

A leg already in a link → `409`. Unlinking a transfer or card payment turns the legs back into `EXPENSE` / `INCOME`
with no category. A refund stays a `REFUND`.

## Categories

| Method | Path | Notes |
|---|---|---|
| GET | `/categories` | `[{id, name, categoryType, icon, color, systemKey, isSystem}]` |
| POST | `/categories` | `{name, categoryType, icon?, color?}`. `409` on a duplicate name (case-insensitive) |
| PATCH | `/categories/{id}` | `name`, `icon`, `color` |
| DELETE | `/categories/{id}` | `409` if a budget uses it. Transactions become uncategorised |

`icon` values are Material icon names (`restaurant`, `shopping_bag`, …). `color` is `#RRGGBB`.

## Ingestion (Android SMS)

The device parses SMS itself. Requests never contain the SMS body.

| Method | Path | Notes |
|---|---|---|
| POST | `/ingestion/events` | batch of parsed SMS events (1–200). Per-event result |
| POST | `/ingestion/sync` | replays offline outbox operations. Per-operation result |
| GET | `/ingestion/status` | per-source counts, plus recent events that need attention |
| POST | `/ingestion/events/{id}/assign` | `{accountId}` for a `NEEDS_ACCOUNT` event → creates the transaction, returns it |
| GET | `/ingestion/rules` | supported institutions and their SMS sender codes |

```json
POST /api/v1/ingestion/events
{
  "deviceId": "a1b2c3", "deviceName": "Pixel 9",
  "events": [{
    "eventId": "sms_001",
    "eventHash": "5f2c…(64 lowercase hex)",
    "sender": "AX-AXISBK",
    "receivedAt": "2026-11-08T14:30:00+05:30",
    "parserId": "axis.v1",
    "parsed": {
      "amount": "450.00", "direction": "DEBIT",
      "transactionType": "EXPENSE",
      "paymentMethod": "UPI",
      "lastFour": "1234",
      "institution": "Axis Bank",
      "merchant": "SWIGGY",
      "referenceNumber": "123456789012",
      "transactionDate": "2026-11-08",
      "counterpartyLastFour": null,
      "availableBalance": null
    }
  }]
}
→ 200
{ "results": [{ "eventId": "sms_001", "status": "CREATED", "transactionId": "…", "possibleDuplicateOf": null }] }
```

- `parsed.transactionType` is optional. The default is `EXPENSE` for a DEBIT and `INCOME` for a CREDIT. A parser may
  send `ATM_WITHDRAWAL`, `CARD_PAYMENT`, `REFUND` or `INVESTMENT`.
- `status` ∈ `CREATED · DUPLICATE · NEEDS_ACCOUNT · IGNORED · FAILED`.
  - `DUPLICATE` is either the same `eventHash` from the same device, or the same reference on the same account and
    direction. Where known, `transactionId` points at the existing transaction.
  - `IGNORED` means the parsed values were invalid (non-positive amount, unknown direction). `errorCode` says why.
- **Account matching.** Active accounts with the same `lastFour`. Some banks (ICICI) show only three digits, so a
  3-digit value matches accounts whose last four end with it. If several match, `institution` narrows them down.
  If none or several remain → `NEEDS_ACCOUNT`.
- **Time.** `receivedAt` is used. If `transactionDate` is a different calendar day (a delayed SMS), the time becomes
  12:00 on `transactionDate`.
- **Card payments.** A `CARD_PAYMENT` debit whose `counterpartyLastFour` matches one of the user's cards also gets a
  card-side CREDIT leg. An existing unlinked credit of the same amount within 3 days is reused if there is one. The
  two legs are linked as `CARD_PAYMENT`.

`POST /ingestion/sync`:

```json
{ "deviceId": "a1b2c3", "operations": [
  { "opId": "op-1", "type": "CREATE_TRANSACTION", "payload": { …create body with client id… } },
  { "opId": "op-2", "type": "UPDATE_TRANSACTION", "transactionId": "…", "payload": { …patch body… } },
  { "opId": "op-3", "type": "DELETE_TRANSACTION", "transactionId": "…" },
  { "opId": "op-4", "type": "CATEGORIZE", "transactionId": "…", "payload": { "categoryId": "…" } },
  { "opId": "op-5", "type": "EXCLUDE", "transactionId": "…", "payload": { "excluded": true } } ] }
→ 200 { "results": [{ "opId": "op-1", "status": "APPLIED", "httpStatus": 201, "detail": null, "transactionId": "…" }] }
```

Operations run in order, each in its own DB transaction. One failing (`status: "FAILED"`, plus the HTTP status and
detail it would have returned) doesn't stop the rest. Deleting a transaction that's already gone counts as `APPLIED`.

`GET /ingestion/status`:

```json
{ "sources": [{ "id": "…", "sourceType": "ANDROID_SMS", "deviceId": "a1b2c3", "deviceName": "Pixel 9",
                "lastSeenAt": "…", "counts": { "CREATED": 41, "DUPLICATE": 3, "NEEDS_ACCOUNT": 1 } }],
  "attention": [{ "id": "…", "sender": "AX-AXISBK", "receivedAt": "…", "status": "NEEDS_ACCOUNT",
                  "errorCode": null, "parsed": { … }, "transactionId": null }] }
```

`attention` lists the 50 most recent `NEEDS_ACCOUNT` / `FAILED` / `IGNORED` events.

## Statements

The backend sends the uploaded file to the internal parser service, stores the parsed rows and **discards the file**.
Only its SHA-256 is kept, so the same file can't be imported twice. A PDF password is used for that one call and
never stored or logged.

| Method | Path | Notes |
|---|---|---|
| POST | `/statements/upload` | multipart: `file`, `accountId`, optional `password`. ≤ 10 MB; `.pdf`, `.csv`, `.xlsx`. → `201` import. Same file again → `200` with the existing import |
| GET | `/statements` | imports, newest first |
| GET | `/statements/{id}` | import |
| GET | `/statements/{id}/preview` | `{import, rows: [...]}` |
| PATCH | `/statements/{id}/rows` | `[{rowId, selected}]` → preview |
| POST | `/statements/{id}/confirm` | creates selected rows as transactions in one DB transaction → import (`status: CONFIRMED`, `importedCount`) |
| DELETE | `/statements/{id}` | deletes the import and its rows. Confirmed transactions stay |

Upload errors: `413` (too large); `422` with `code` set to one of `PASSWORD_REQUIRED · WRONG_PASSWORD ·
UNSUPPORTED_FORMAT · NO_TRANSACTIONS_FOUND · CORRUPT_FILE`; `503` (parser unavailable). Nothing is stored when an
upload fails.

Import: `{id, accountId, fileName, fileType, status (PARSED|CONFIRMED), periodStart, periodEnd, rowCount,
duplicateCount, selectedCount, importedCount, createdAt}`.

Row: `{id, rowNumber, transactionDate, amount, direction, description, reference, runningBalance, duplicateOf,
selected}`.

- **Duplicates.** A row is a duplicate when the account already has a transaction with the same reference and
  direction. Without a reference, it's a duplicate when an existing transaction has the same amount and direction
  within a day and isn't already claimed by another row. Duplicates start with `selected = false`.
- **Confirming.** Rows become `EXPENSE` (DEBIT) or `INCOME` (CREDIT) with `source=STATEMENT` and time 12:00 on the
  row's date. The merchant name comes from the description, and merchant rules categorise them. A row whose reference
  already exists is skipped.

### Internal parser service (not exposed publicly)

`POST {PROCESSING_URL}/parse`, multipart `file`, optional `password`, header `X-Internal-Token` →
`200 {detectedFormat, periodStart, periodEnd, rows: [{rowNumber, transactionDate, amount, direction, description,
reference, runningBalance}]}`, or `422 {code, message}` using the codes above. `GET /health` → `{"status": "ok"}`.

## Budgets

| Method | Path | Notes |
|---|---|---|
| GET | `/budgets?month=2026-11` | `[{id, categoryId, categoryName, month, amount, spent, remaining, percentUsed, status}]`; `status` = `OK` / `WARN` (≥ 80%) / `OVER` (> 100%) |
| POST | `/budgets` | `{categoryId, month, amount}` → `201`. The category must be EXPENSE-type. `409` if one exists for that month |
| PATCH | `/budgets/{id}` | `{amount}` |
| DELETE | `/budgets/{id}` | |
| POST | `/budgets/copy` | `{fromMonth, toMonth}` → the budgets created in `toMonth`. Existing ones are left as they are |

`spent` = EXPENSE − REFUND in that category during the month, excluding `isExcluded`. `remaining` can go negative.

## Recurring payments (EMI, subscriptions, autopay, rent, bills)

| Method | Path | Notes |
|---|---|---|
| GET | `/recurring` | active first |
| POST | `/recurring` | `{name, kind, amount, frequency, nextDueDate, accountId?, categoryId?, endDate?, totalInstalments?}` |
| PATCH | `/recurring/{id}` | any of the above + `isActive` |
| DELETE | `/recurring/{id}` | |
| POST | `/recurring/{id}/mark-paid` | moves `nextDueDate` forward one period and counts the instalment. It deactivates when past `endDate` or out of instalments |
| GET | `/recurring/suggestions` | merchants charged a similar amount (±5%) roughly monthly, 3+ times in 6 months, not yet tracked |

`kind` ∈ `EMI · SUBSCRIPTION · AUTOPAY · RENT · BILL`. `frequency` ∈ `WEEKLY · MONTHLY · QUARTERLY · YEARLY`.
Response adds `{id, paidInstalments, remainingInstalments, isActive}`.

## Analytics

Computed on read; `isExcluded` rows are left out. The rules are in
[architecture.md §7](architecture.md#7-financial-correctness-rules).

| Method | Path | Returns |
|---|---|---|
| GET | `/analytics/summary?month=` | `{month, totalIncome, totalExpenses, totalInvestments, cashWithdrawn, netSavings, savingsRate, creditCardOutstanding, transactionCount}` |
| GET | `/analytics/category-breakdown?month=` | `[{categoryId, name, color, amount, share}]`, largest first. Uncategorised is `categoryId: null`, name "Uncategorized" |
| GET | `/analytics/merchant-breakdown?month=&upiAppId=&categoryId=` | spend per app / merchant (Flipkart, Swiggy, …) and category: `[{merchantId, name, categoryId, categoryName, categoryColor, amount, count, share}]`, largest first. EXPENSE − REFUND; free-text payees group by name (`merchantId: null`); transactions without a merchant are left out. `count` = purchases |
| GET | `/analytics/monthly-trend?months=6` | `[{month, income, expenses, investments}]`, oldest first, ending with the current month |
| GET | `/analytics/cash-flow?month=` | `[{date, income, expenses}]`, one per day of the month |
| GET | `/analytics/net-savings?months=12` | `[{month, netSavings, savingsRate}]` |
| GET | `/analytics/upcoming-payments?days=30` | `[{kind: CARD_DUE \| RECURRING, name, dueDate, amount, accountId, recurringId}]`, soonest first |

`totalExpenses` = EXPENSE − REFUND. `netSavings` = income − expenses − investments. `savingsRate` = netSavings /
income × 100 (2 decimals; `null` when income is 0). `share` is a percentage with 2 decimals. `month` defaults to the
current month and `months` is capped at 24. For a card due, the amount is the card's current outstanding.
