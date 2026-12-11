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
