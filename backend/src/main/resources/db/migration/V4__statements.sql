-- The uploaded file itself is never stored: only its SHA-256 (to stop re-imports) and the parsed rows.
CREATE TABLE statement_imports (
    id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id         UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    account_id      UUID NOT NULL REFERENCES financial_accounts(id) ON DELETE CASCADE,
    file_name       VARCHAR(255) NOT NULL,
    file_type       VARCHAR(10)  NOT NULL CHECK (file_type IN ('PDF','CSV','XLSX')),
    file_sha256     CHAR(64)     NOT NULL,
    detected_format VARCHAR(30),
    status          VARCHAR(20)  NOT NULL CHECK (status IN ('PARSED','CONFIRMED')),
    period_start    DATE,
    period_end      DATE,
    imported_count  INT NOT NULL DEFAULT 0,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (user_id, file_sha256)
);

CREATE TABLE statement_import_rows (
    id               UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    import_id        UUID NOT NULL REFERENCES statement_imports(id) ON DELETE CASCADE,
    row_number       INT NOT NULL,
    transaction_date DATE NOT NULL,
    amount           NUMERIC(14,2) NOT NULL CHECK (amount > 0),
    direction        VARCHAR(10) NOT NULL CHECK (direction IN ('DEBIT','CREDIT')),
    description      TEXT,
    reference        VARCHAR(255),
    running_balance  NUMERIC(14,2),
    duplicate_of     UUID REFERENCES transactions(id) ON DELETE SET NULL,
    selected         BOOLEAN NOT NULL DEFAULT TRUE,
    UNIQUE (import_id, row_number)
);

ALTER TABLE transactions
    ADD CONSTRAINT fk_transactions_statement_import
    FOREIGN KEY (statement_import_id) REFERENCES statement_imports(id) ON DELETE SET NULL;
