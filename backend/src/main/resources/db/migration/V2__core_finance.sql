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

CREATE TABLE credit_card_details (
    account_id      UUID PRIMARY KEY REFERENCES financial_accounts(id) ON DELETE CASCADE,
    card_network    VARCHAR(30),
    credit_limit    NUMERIC(14,2) CHECK (credit_limit IS NULL OR credit_limit >= 0),
    statement_day   SMALLINT CHECK (statement_day   IS NULL OR statement_day   BETWEEN 1 AND 31),
    payment_due_day SMALLINT CHECK (payment_due_day IS NULL OR payment_due_day BETWEEN 1 AND 31),
    annual_fee      NUMERIC(14,2) NOT NULL DEFAULT 0 CHECK (annual_fee >= 0),
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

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
CREATE INDEX idx_transaction_links_to ON transaction_links (to_transaction_id);
