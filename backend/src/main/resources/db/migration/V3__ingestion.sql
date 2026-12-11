CREATE TABLE ingestion_sources (
    id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id      UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    source_type  VARCHAR(20)  NOT NULL CHECK (source_type IN ('ANDROID_SMS','STATEMENT','MANUAL')),
    device_id    VARCHAR(100) NOT NULL,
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
    event_hash      CHAR(64)     NOT NULL CHECK (event_hash ~ '^[0-9a-f]{64}$'),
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

ALTER TABLE transactions
    ADD CONSTRAINT fk_transactions_ingestion_event
    FOREIGN KEY (ingestion_event_id) REFERENCES ingestion_events(id) ON DELETE SET NULL;
