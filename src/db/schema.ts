export const SCHEMA_VERSION = 1;

export const MIGRATIONS: Record<number, string> = {
  1: `
    PRAGMA journal_mode = WAL;

    CREATE TABLE IF NOT EXISTS accounts (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL,
      type TEXT NOT NULL,           -- bank | credit_card | upi | wallet | cash | loan
      institution TEXT,
      last4 TEXT,
      color INTEGER NOT NULL DEFAULT 0,
      archived INTEGER NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL DEFAULT (datetime('now'))
    );

    CREATE TABLE IF NOT EXISTS categories (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL UNIQUE,
      icon TEXT NOT NULL,
      color INTEGER NOT NULL DEFAULT 0,
      sort INTEGER NOT NULL DEFAULT 0
    );

    CREATE TABLE IF NOT EXISTS recurring (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL,
      kind TEXT NOT NULL,           -- emi | autopay | subscription
      account_id INTEGER REFERENCES accounts(id) ON DELETE SET NULL,
      category_id INTEGER REFERENCES categories(id) ON DELETE SET NULL,
      amount_paise INTEGER NOT NULL,
      frequency TEXT NOT NULL,      -- weekly | monthly | quarterly | yearly
      start_date TEXT NOT NULL,
      next_due TEXT NOT NULL,
      end_date TEXT,
      total_installments INTEGER,
      paid_installments INTEGER NOT NULL DEFAULT 0,
      merchant TEXT,
      active INTEGER NOT NULL DEFAULT 1,
      created_at TEXT NOT NULL DEFAULT (datetime('now'))
    );

    CREATE TABLE IF NOT EXISTS transactions (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      account_id INTEGER REFERENCES accounts(id) ON DELETE SET NULL,
      category_id INTEGER REFERENCES categories(id) ON DELETE SET NULL,
      recurring_id INTEGER REFERENCES recurring(id) ON DELETE SET NULL,
      amount_paise INTEGER NOT NULL,
      kind TEXT NOT NULL,           -- debit | credit
      occurred_at TEXT NOT NULL,    -- ISO date yyyy-MM-dd
      merchant TEXT,
      note TEXT,
      method TEXT NOT NULL DEFAULT 'other', -- upi | card | netbanking | autopay | emi | cash | atm | other
      source TEXT NOT NULL DEFAULT 'manual', -- manual | sms | import
      ref_no TEXT,
      raw_text TEXT,
      dedupe_key TEXT UNIQUE,
      created_at TEXT NOT NULL DEFAULT (datetime('now'))
    );

    CREATE INDEX IF NOT EXISTS idx_tx_date ON transactions(occurred_at DESC);
    CREATE INDEX IF NOT EXISTS idx_tx_account ON transactions(account_id);
    CREATE INDEX IF NOT EXISTS idx_tx_category ON transactions(category_id);

    INSERT OR IGNORE INTO categories (name, icon, color, sort) VALUES
      ('Food & Dining', 'restaurant', 1, 1),
      ('Groceries', 'cart', 2, 2),
      ('Shopping', 'bag-handle', 4, 3),
      ('Transport', 'car', 0, 4),
      ('Bills & Utilities', 'flash', 3, 5),
      ('Rent & Home', 'home', 6, 6),
      ('EMI & Loans', 'card', 7, 7),
      ('Subscriptions', 'play-circle', 5, 8),
      ('Health', 'medkit', 2, 9),
      ('Entertainment', 'game-controller', 4, 10),
      ('Travel', 'airplane', 0, 11),
      ('Transfers', 'swap-horizontal', 3, 12),
      ('Income', 'trending-up', 5, 13),
      ('Other', 'ellipsis-horizontal-circle', 7, 14);
  `,
};
