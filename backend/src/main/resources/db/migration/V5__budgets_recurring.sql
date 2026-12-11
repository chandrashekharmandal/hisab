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
CREATE INDEX idx_budgets_category ON budgets (category_id);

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
    paid_instalments  INT NOT NULL DEFAULT 0 CHECK (paid_instalments >= 0),
    is_active         BOOLEAN NOT NULL DEFAULT TRUE,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at        TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX idx_recurring_user_due ON recurring_transactions (user_id, is_active, next_due_date);
