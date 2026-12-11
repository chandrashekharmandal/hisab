-- UPI apps the user pays with (Google Pay, PhonePe, ...). Each can be linked to the bank account (or RuPay
-- credit card) it debits. Transactions paid by UPI can record which app was used.
CREATE TABLE upi_apps (
    id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id           UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    provider          VARCHAR(20) NOT NULL CHECK (provider IN
        ('GOOGLE_PAY','PHONEPE','PAYTM','BHIM','AMAZON_PAY','CRED','WHATSAPP_PAY','MOBIKWIK','SUPER_MONEY',
         'NAVI','POP','OTHER')),
    display_name      VARCHAR(60) NOT NULL,
    upi_id            VARCHAR(100) CHECK (upi_id ~ '^[a-z0-9._-]{2,64}@[a-z0-9]{2,32}$'),
    linked_account_id UUID REFERENCES financial_accounts(id) ON DELETE SET NULL,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at        TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX idx_upi_apps_user ON upi_apps (user_id);
CREATE UNIQUE INDEX uq_upi_apps_user_upi_id ON upi_apps (user_id, upi_id) WHERE upi_id IS NOT NULL;
CREATE INDEX idx_upi_apps_linked_account ON upi_apps (linked_account_id);

ALTER TABLE transactions ADD COLUMN upi_app_id UUID REFERENCES upi_apps(id) ON DELETE SET NULL;
CREATE INDEX idx_transactions_upi_app ON transactions (upi_app_id, transaction_at DESC) WHERE upi_app_id IS NOT NULL;
