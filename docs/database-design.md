# Hisab — Database design

PostgreSQL, migrated by Flyway (`backend/src/main/resources/db/migration`). Conventions:

- `UUID` primary keys (`gen_random_uuid()`, built in since PG 13). Clients may supply the UUID for idempotent creates.
- Money: `NUMERIC(14,2)`. Never `float`/`double`.
- Instants: `TIMESTAMPTZ`. Calendar values (budget month, statement day): `DATE` / `SMALLINT`.
- Every user-owned table has `user_id … REFERENCES users(id) ON DELETE CASCADE`, so deleting the user deletes
  everything.
- Enumerations are `VARCHAR` + `CHECK`, which is easier to change in a migration than a PG `ENUM`.
- `updated_at` is maintained by the application (JPA `@PreUpdate`), not triggers.

Differences from the original blueprint, and why:

| Change | Reason |
|---|---|
| `transaction_type` is the money's *purpose*; new `payment_method` column holds UPI/CARD/… | analytics depend on purpose; one column can't hold both meanings |
| `last_four` on `financial_accounts` (not only on cards) | bank account SMS ("A/c XX1234") is matched the same way as card SMS |
| `opening_balance` + `opening_balance_date` on accounts | card outstanding can't be computed without a starting point |
| `users.timezone` | month boundaries for analytics |
| `users.email` nullable | Firebase phone sign-in has no email |
| Categories and merchant rules seeded **per user** (`user_id NOT NULL`) | simpler queries; user can rename/delete defaults |
| New `statement_import_rows` staging table | needed for preview → confirm |
| Ref-number unique index includes `direction` | a refund can carry the original purchase's reference |
| Unmatched SMS stays in `ingestion_events` (`NEEDS_ACCOUNT`) instead of creating a transaction | keeps `transactions.account_id NOT NULL` |
| `categories.system_key` (e.g. `FOOD`, `TRANSFERS`) replaces `is_system` | code can find "Transfers" even after the user renames it; `isSystem` in the API is `systemKey != null` |
| `created_at` / `updated_at` set by JPA callbacks | the response can return them without re-reading the row |
| `ingestion_sources.device_id` NOT NULL; `event_hash` checked as 64 lowercase hex | every SMS source is a device |
| `statement_imports`: no `storage_key`, `claimed_at` or `UPLOADED/PROCESSING/FAILED` states; adds `detected_format`, `imported_count` | files are parsed in memory and never stored; failed uploads store nothing |
| `recurring_transactions.paid_instalments` | instalments paid / remaining for EMIs |
| `budgets.category_id` index | the RESTRICT check on category delete |

## Tables

### users

```sql
CREATE TABLE users (
    id               UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    auth_provider    VARCHAR(30)  NOT NULL DEFAULT 'FIREBASE',
    auth_subject     VARCHAR(255) NOT NULL,
    email            VARCHAR(255),
    display_name     VARCHAR(100),
    timezone         VARCHAR(50)  NOT NULL DEFAULT 'Asia/Kolkata',
    default_currency CHAR(3)      NOT NULL DEFAULT 'INR',
    created_at       TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_at       TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    UNIQUE (auth_provider, auth_subject)
);
```

### financial_accounts

```sql
CREATE TABLE financial_accounts (
    id                   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id              UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    account_name         VARCHAR(100) NOT NULL,
    institution          VARCHAR(100),
    account_type         VARCHAR(30)  NOT NULL
        CHECK (account_type IN ('BANK_ACCOUNT','CREDIT_CARD','CASH','WALLET')),
    last_four            CHAR(4) CHECK (last_four ~ '^[0-9]{4}$'),
    currency             CHAR(3)       NOT NULL DEFAULT 'INR',
    opening_balance      NUMERIC(14,2) NOT NULL DEFAULT 0,
    opening_balance_date DATE,
    is_active            BOOLEAN       NOT NULL DEFAULT TRUE,
    created_at           TIMESTAMPTZ   NOT NULL DEFAULT NOW(),
    updated_at           TIMESTAMPTZ   NOT NULL DEFAULT NOW()
);
CREATE INDEX idx_accounts_user ON financial_accounts (user_id);
```

For a credit card, `opening_balance` is the outstanding amount owed (positive). `DELETE /accounts/{id}` sets
`is_active = false`, and archived accounts keep their history.

### credit_card_details

```sql
CREATE TABLE credit_card_details (
    account_id      UUID PRIMARY KEY REFERENCES financial_accounts(id) ON DELETE CASCADE,
    card_network    VARCHAR(30),
    credit_limit    NUMERIC(14,2) CHECK (credit_limit IS NULL OR credit_limit >= 0),
    statement_day   SMALLINT CHECK (statement_day   IS NULL OR statement_day   BETWEEN 1 AND 31),
    payment_due_day SMALLINT CHECK (payment_due_day IS NULL OR payment_due_day BETWEEN 1 AND 31),
    annual_fee      NUMERIC(14,2) NOT NULL DEFAULT 0,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
```

The service checks that the referenced account has `account_type = 'CREDIT_CARD'`. Day 31 falls back to the last day of
shorter months.

### categories

```sql
CREATE TABLE categories (
    id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id       UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    name          VARCHAR(100) NOT NULL,
    category_type VARCHAR(20)  NOT NULL
        CHECK (category_type IN ('EXPENSE','INCOME','INVESTMENT','TRANSFER')),
    icon          VARCHAR(50),
    color         VARCHAR(20),
    system_key    VARCHAR(30),
    created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at    TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE UNIQUE INDEX uq_categories_user_name ON categories (user_id, lower(name));
CREATE UNIQUE INDEX uq_categories_user_system_key ON categories (user_id, system_key) WHERE system_key IS NOT NULL;
```

Seeded at first `POST /auth/sync`: Food & Dining, Groceries, Shopping, Transportation, Fuel, Rent, Utilities,
Entertainment, Travel, Healthcare, Education, EMI & Loans, Subscriptions, Fees & Charges, Other (EXPENSE); Salary,
Interest, Other Income (INCOME); Investments (INVESTMENT); Transfers, Card Payments (TRANSFER).
Deleting a category sets `category_id = NULL` on its transactions (`ON DELETE SET NULL`). Deleting a category with a
budget will be blocked by the API once budgets exist (Phase 8). The category type can't change after creation.
About 26 merchants (Swiggy, Zomato, Amazon, Uber, Netflix, IRCTC, Zerodha…) and their rules are seeded per user in
the same transaction, right after the categories.

### merchants · merchant_rules

```sql
CREATE TABLE merchants (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id             UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    canonical_name      VARCHAR(255) NOT NULL,
    default_category_id UUID REFERENCES categories(id) ON DELETE SET NULL,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE UNIQUE INDEX uq_merchants_user_name ON merchants (user_id, lower(canonical_name));

CREATE TABLE merchant_rules (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id     UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    pattern     VARCHAR(255) NOT NULL,
    match_type  VARCHAR(10)  NOT NULL CHECK (match_type IN ('CONTAINS','PREFIX','REGEX')),
    merchant_id UUID NOT NULL REFERENCES merchants(id) ON DELETE CASCADE,
    category_id UUID REFERENCES categories(id) ON DELETE SET NULL,
    priority    INT NOT NULL DEFAULT 100,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX idx_merchant_rules_user ON merchant_rules (user_id, priority);
```

Matching works on the upper-cased merchant text with whitespace collapsed. The rule with the lowest `priority` wins.
When the user re-categorises a transaction from a known merchant, the API can save that choice as a user rule with
priority 10.

### transactions

```sql
CREATE TABLE transactions (
    id                      UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id                 UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    account_id              UUID NOT NULL REFERENCES financial_accounts(id) ON DELETE CASCADE,
    category_id             UUID REFERENCES categories(id) ON DELETE SET NULL,
    merchant_id             UUID REFERENCES merchants(id) ON DELETE SET NULL,

    amount                  NUMERIC(14,2) NOT NULL CHECK (amount > 0),
    currency                CHAR(3)       NOT NULL DEFAULT 'INR',
    direction               VARCHAR(10)   NOT NULL CHECK (direction IN ('DEBIT','CREDIT')),
    transaction_type        VARCHAR(20)   NOT NULL CHECK (transaction_type IN
        ('EXPENSE','INCOME','REFUND','TRANSFER','CARD_PAYMENT','INVESTMENT','ATM_WITHDRAWAL')),
    payment_method          VARCHAR(20)   NOT NULL DEFAULT 'OTHER' CHECK (payment_method IN
        ('UPI','CARD','NETBANKING','NEFT_IMPS_RTGS','AUTOPAY','ATM','CASH','WALLET','OTHER')),

    merchant_name           VARCHAR(255),
    description             TEXT,
    transaction_at          TIMESTAMPTZ   NOT NULL,

    source                  VARCHAR(20)   NOT NULL CHECK (source IN ('MANUAL','SMS','STATEMENT')),
    external_transaction_id VARCHAR(255),
    fingerprint             CHAR(64),
    ingestion_event_id      UUID,
    statement_import_id     UUID,
    possible_duplicate_of   UUID REFERENCES transactions(id) ON DELETE SET NULL,

    is_pending              BOOLEAN NOT NULL DEFAULT FALSE,
    is_excluded             BOOLEAN NOT NULL DEFAULT FALSE,
    created_at              TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at              TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CHECK (direction = 'CREDIT' OR transaction_type NOT IN ('INCOME','REFUND')),
    CHECK (direction = 'DEBIT'  OR transaction_type NOT IN ('EXPENSE','ATM_WITHDRAWAL','INVESTMENT'))
);

CREATE INDEX idx_transactions_user_date    ON transactions (user_id, transaction_at DESC);
CREATE INDEX idx_transactions_account_date ON transactions (account_id, transaction_at DESC);
CREATE INDEX idx_transactions_category     ON transactions (user_id, category_id);
CREATE INDEX idx_transactions_fingerprint  ON transactions (user_id, fingerprint);
CREATE UNIQUE INDEX uq_transaction_external_ref
    ON transactions (account_id, direction, external_transaction_id)
    WHERE external_transaction_id IS NOT NULL;
```

The two type/direction checks reject impossible combinations, such as an INCOME debit or an EXPENSE credit.
`TRANSFER` and `CARD_PAYMENT` can go either way. `fingerprint = SHA-256(account_id | amount | direction | local date |
normalised merchant)` is used only to *find* Level-3 candidates, never as a unique key. The service also checks that
`account_id`, `category_id` and `merchant_id` belong to the caller.

`ingestion_event_id` and `statement_import_id` get their foreign keys in later migrations (Phases 5 and 6), when those
tables are created.

### transaction_links

```sql
CREATE TABLE transaction_links (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id             UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    from_transaction_id UUID NOT NULL REFERENCES transactions(id) ON DELETE CASCADE,
    to_transaction_id   UUID NOT NULL REFERENCES transactions(id) ON DELETE CASCADE,
    link_type           VARCHAR(20) NOT NULL CHECK (link_type IN ('TRANSFER','CARD_PAYMENT','REFUND')),
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (from_transaction_id, to_transaction_id),
    CHECK (from_transaction_id <> to_transaction_id)
);
```

`from` is the DEBIT leg (or, for `REFUND`, the original purchase). Linking a pair sets both legs' `transaction_type` in
the same DB transaction.

### upi_apps

```sql
CREATE TABLE upi_apps (
    id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id           UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    provider          VARCHAR(20) NOT NULL CHECK (provider IN ('GOOGLE_PAY','PHONEPE','PAYTM','BHIM', …, 'OTHER')),
    display_name      VARCHAR(60) NOT NULL,
    upi_id            VARCHAR(100) CHECK (upi_id ~ '^[a-z0-9._-]{2,64}@[a-z0-9]{2,32}$'),
    linked_account_id UUID REFERENCES financial_accounts(id) ON DELETE SET NULL,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at        TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE UNIQUE INDEX uq_upi_apps_user_upi_id ON upi_apps (user_id, upi_id) WHERE upi_id IS NOT NULL;

ALTER TABLE transactions ADD COLUMN upi_app_id UUID REFERENCES upi_apps(id) ON DELETE SET NULL;
```

A UPI app isn't an account: it holds no balance and moves money out of its linked bank account, so balances stay on
`financial_accounts`. The tag on a transaction only says which app was used. UPI apps are deleted outright (no archive);
their transactions keep `payment_method = 'UPI'`.

### budgets

```sql
CREATE TABLE budgets (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id     UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    category_id UUID NOT NULL REFERENCES categories(id) ON DELETE RESTRICT,
    month_start DATE NOT NULL CHECK (EXTRACT(DAY FROM month_start) = 1),
    amount      NUMERIC(14,2) NOT NULL CHECK (amount > 0),
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (user_id, category_id, month_start)
);
```

### recurring_transactions

```sql
CREATE TABLE recurring_transactions (
    id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id           UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    account_id        UUID REFERENCES financial_accounts(id) ON DELETE SET NULL,
    category_id       UUID REFERENCES categories(id) ON DELETE SET NULL,
    name              VARCHAR(100) NOT NULL,
    kind              VARCHAR(20)  NOT NULL CHECK (kind IN ('EMI','SUBSCRIPTION','AUTOPAY','RENT','BILL')),
    amount            NUMERIC(14,2) NOT NULL CHECK (amount > 0),
    frequency         VARCHAR(10)  NOT NULL CHECK (frequency IN ('WEEKLY','MONTHLY','QUARTERLY','YEARLY')),
    next_due_date     DATE NOT NULL,
    end_date          DATE,
    total_instalments INT CHECK (total_instalments IS NULL OR total_instalments > 0),
    is_active         BOOLEAN NOT NULL DEFAULT TRUE,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at        TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
```

### ingestion_sources · ingestion_events

```sql
CREATE TABLE ingestion_sources (
    id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id      UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    source_type  VARCHAR(20) NOT NULL CHECK (source_type IN ('ANDROID_SMS','STATEMENT','MANUAL')),
    device_id    VARCHAR(100),
    device_name  VARCHAR(100),
    last_seen_at TIMESTAMPTZ,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (user_id, source_type, device_id)
);

CREATE TABLE ingestion_events (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id         UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    source_id       UUID NOT NULL REFERENCES ingestion_sources(id) ON DELETE CASCADE,
    client_event_id VARCHAR(100) NOT NULL,
    event_hash      CHAR(64)     NOT NULL,
    sender          VARCHAR(20)  NOT NULL,
    received_at     TIMESTAMPTZ  NOT NULL,
    parsed_payload  JSONB        NOT NULL,
    status          VARCHAR(20)  NOT NULL CHECK (status IN
        ('CREATED','DUPLICATE','NEEDS_ACCOUNT','IGNORED','FAILED')),
    error_code      VARCHAR(50),
    transaction_id  UUID REFERENCES transactions(id) ON DELETE SET NULL,
    attempts        INT NOT NULL DEFAULT 1,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    processed_at    TIMESTAMPTZ,
    UNIQUE (source_id, event_hash)
);
CREATE INDEX idx_ingestion_events_user_status ON ingestion_events (user_id, status, created_at DESC);
```

`parsed_payload` holds only normalised fields (amount, direction, last four, merchant text, reference, date, method),
never the SMS body. When the user deletes an SMS-created transaction, the event row stays, so a re-sync can't
resurrect it.

### statement_imports · statement_import_rows

The as-built version is in `V4__statements.sql` (see the change table above). The original draft follows.

```sql
CREATE TABLE statement_imports (
    id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id       UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    account_id    UUID NOT NULL REFERENCES financial_accounts(id) ON DELETE CASCADE,
    file_name     VARCHAR(255) NOT NULL,
    file_type     VARCHAR(10)  NOT NULL CHECK (file_type IN ('PDF','CSV','XLSX')),
    file_sha256   CHAR(64)     NOT NULL,
    storage_key   VARCHAR(255),
    status        VARCHAR(20)  NOT NULL CHECK (status IN
        ('UPLOADED','PROCESSING','PARSED','CONFIRMED','FAILED')),
    error_message VARCHAR(500),
    period_start  DATE,
    period_end    DATE,
    claimed_at    TIMESTAMPTZ,
    created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (user_id, file_sha256)
);

CREATE TABLE statement_import_rows (
    id                    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    import_id             UUID NOT NULL REFERENCES statement_imports(id) ON DELETE CASCADE,
    row_number            INT NOT NULL,
    transaction_date      DATE NOT NULL,
    amount                NUMERIC(14,2) NOT NULL CHECK (amount > 0),
    direction             VARCHAR(10) NOT NULL CHECK (direction IN ('DEBIT','CREDIT')),
    description           TEXT,
    reference             VARCHAR(255),
    running_balance       NUMERIC(14,2),
    duplicate_of          UUID REFERENCES transactions(id) ON DELETE SET NULL,
    selected              BOOLEAN NOT NULL DEFAULT TRUE,
    UNIQUE (import_id, row_number)
);
```

`storage_key` is cleared once the file is deleted. Rows flagged `duplicate_of` start with `selected = false`.

## Migration plan

| Migration | Phase | Contents |
|---|---|---|
| `V1__users.sql` | 1 | users |
| `V2__core_finance.sql` | 2 | financial_accounts, credit_card_details, categories, merchants, merchant_rules, transactions, transaction_links |
| `V3__ingestion.sql` | 5 | ingestion_sources, ingestion_events, FK on transactions.ingestion_event_id |
| `V4__statements.sql` | 6 | statement_imports, statement_import_rows, FK on transactions.statement_import_id |
| `V5__budgets_recurring.sql` | 8 | budgets, recurring_transactions |
| `V6__upi_apps.sql` | post-10 | upi_apps, transactions.upi_app_id |

Each phase adds only the tables it needs, so every migration is tested by that phase's integration tests.

## Core analytics query (shape)

```sql
-- monthly summary for :user_id, month [:from, :to) in the user's timezone
SELECT
  SUM(amount) FILTER (WHERE transaction_type = 'INCOME')                         AS income,
  SUM(amount) FILTER (WHERE transaction_type = 'EXPENSE')
    - COALESCE(SUM(amount) FILTER (WHERE transaction_type = 'REFUND'), 0)        AS expenses,
  SUM(amount) FILTER (WHERE transaction_type = 'INVESTMENT')                     AS investments,
  SUM(amount) FILTER (WHERE transaction_type = 'ATM_WITHDRAWAL')                 AS cash_withdrawn,
  COUNT(*)                                                                       AS transaction_count
FROM transactions
WHERE user_id = :user_id
  AND is_excluded = FALSE
  AND transaction_at >= :from AND transaction_at < :to;
```
