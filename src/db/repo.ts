import type { SQLiteDatabase } from 'expo-sqlite';

import type { Account, Category, Recurring, Transaction, TransactionRow, TxKind, TxMethod } from './types';
import { advance } from '@/lib/dates';

// ---------- Accounts ----------

export async function listAccounts(db: SQLiteDatabase, includeArchived = false): Promise<Account[]> {
  return db.getAllAsync<Account>(
    `SELECT * FROM accounts ${includeArchived ? '' : 'WHERE archived = 0'} ORDER BY name`,
  );
}

export async function getAccount(db: SQLiteDatabase, id: number): Promise<Account | null> {
  return db.getFirstAsync<Account>('SELECT * FROM accounts WHERE id = ?', id);
}

export type AccountInput = Omit<Account, 'id' | 'archived'>;

export async function upsertAccount(db: SQLiteDatabase, input: AccountInput, id?: number): Promise<number> {
  if (id) {
    await db.runAsync(
      'UPDATE accounts SET name=?, type=?, institution=?, last4=?, color=? WHERE id=?',
      input.name, input.type, input.institution, input.last4, input.color, id,
    );
    return id;
  }
  const res = await db.runAsync(
    'INSERT INTO accounts (name, type, institution, last4, color) VALUES (?,?,?,?,?)',
    input.name, input.type, input.institution, input.last4, input.color,
  );
  return res.lastInsertRowId;
}

export async function deleteAccount(db: SQLiteDatabase, id: number): Promise<void> {
  await db.runAsync('DELETE FROM accounts WHERE id = ?', id);
}

export async function findAccountByLast4(db: SQLiteDatabase, last4: string): Promise<Account | null> {
  return db.getFirstAsync<Account>(
    'SELECT * FROM accounts WHERE last4 IS NOT NULL AND last4 = ? AND archived = 0 LIMIT 1',
    last4,
  );
}

// ---------- Categories ----------

export async function listCategories(db: SQLiteDatabase): Promise<Category[]> {
  return db.getAllAsync<Category>('SELECT * FROM categories ORDER BY sort, name');
}

export async function addCategory(db: SQLiteDatabase, name: string, icon: string, color: number): Promise<number> {
  const res = await db.runAsync(
    'INSERT INTO categories (name, icon, color, sort) VALUES (?,?,?, (SELECT COALESCE(MAX(sort),0)+1 FROM categories))',
    name, icon, color,
  );
  return res.lastInsertRowId;
}

// ---------- Transactions ----------

const TX_SELECT = `
  SELECT t.*,
         a.name AS account_name, a.type AS account_type,
         c.name AS category_name, c.icon AS category_icon, c.color AS category_color
  FROM transactions t
  LEFT JOIN accounts a ON a.id = t.account_id
  LEFT JOIN categories c ON c.id = t.category_id
`;

export interface TxFilter {
  from?: string;
  to?: string;
  accountId?: number;
  categoryId?: number;
  kind?: TxKind;
  method?: TxMethod;
  search?: string;
  limit?: number;
  offset?: number;
}

function buildWhere(f: TxFilter): { where: string; params: (string | number)[] } {
  const clauses: string[] = [];
  const params: (string | number)[] = [];
  if (f.from) { clauses.push('t.occurred_at >= ?'); params.push(f.from); }
  if (f.to) { clauses.push('t.occurred_at <= ?'); params.push(f.to); }
  if (f.accountId) { clauses.push('t.account_id = ?'); params.push(f.accountId); }
  if (f.categoryId) { clauses.push('t.category_id = ?'); params.push(f.categoryId); }
  if (f.kind) { clauses.push('t.kind = ?'); params.push(f.kind); }
  if (f.method) { clauses.push('t.method = ?'); params.push(f.method); }
  if (f.search) {
    clauses.push('(t.merchant LIKE ? OR t.note LIKE ? OR t.ref_no LIKE ? OR a.name LIKE ? OR c.name LIKE ?)');
    const like = `%${f.search}%`;
    params.push(like, like, like, like, like);
  }
  return { where: clauses.length ? `WHERE ${clauses.join(' AND ')}` : '', params };
}

export async function listTransactions(db: SQLiteDatabase, f: TxFilter = {}): Promise<TransactionRow[]> {
  const { where, params } = buildWhere(f);
  const limit = f.limit ?? 200;
  const offset = f.offset ?? 0;
  return db.getAllAsync<TransactionRow>(
    `${TX_SELECT} ${where} ORDER BY t.occurred_at DESC, t.id DESC LIMIT ? OFFSET ?`,
    ...params, limit, offset,
  );
}

export async function getTransaction(db: SQLiteDatabase, id: number): Promise<TransactionRow | null> {
  return db.getFirstAsync<TransactionRow>(`${TX_SELECT} WHERE t.id = ?`, id);
}

export type TransactionInput = Omit<Transaction, 'id'>;

export async function insertTransaction(db: SQLiteDatabase, t: TransactionInput): Promise<number> {
  const res = await db.runAsync(
    `INSERT INTO transactions
      (account_id, category_id, recurring_id, amount_paise, kind, occurred_at, merchant, note, method, source, ref_no, raw_text, dedupe_key)
     VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?)`,
    t.account_id, t.category_id, t.recurring_id, t.amount_paise, t.kind, t.occurred_at,
    t.merchant, t.note, t.method, t.source, t.ref_no, t.raw_text, t.dedupe_key,
  );
  return res.lastInsertRowId;
}

/** Inserts unless a transaction with the same dedupe_key exists. Returns id or null if duplicate. */
export async function insertTransactionIfNew(db: SQLiteDatabase, t: TransactionInput): Promise<number | null> {
  if (t.dedupe_key) {
    const dup = await db.getFirstAsync<{ id: number }>(
      'SELECT id FROM transactions WHERE dedupe_key = ?', t.dedupe_key,
    );
    if (dup) return null;
  }
  return insertTransaction(db, t);
}

export async function updateTransaction(db: SQLiteDatabase, id: number, t: TransactionInput): Promise<void> {
  await db.runAsync(
    `UPDATE transactions SET account_id=?, category_id=?, recurring_id=?, amount_paise=?, kind=?, occurred_at=?,
       merchant=?, note=?, method=?, source=?, ref_no=? WHERE id=?`,
    t.account_id, t.category_id, t.recurring_id, t.amount_paise, t.kind, t.occurred_at,
    t.merchant, t.note, t.method, t.source, t.ref_no, id,
  );
}

export async function deleteTransaction(db: SQLiteDatabase, id: number): Promise<void> {
  await db.runAsync('DELETE FROM transactions WHERE id = ?', id);
}

// ---------- Aggregates ----------

export interface Totals { debit: number; credit: number; count: number }

export async function totalsBetween(db: SQLiteDatabase, from: string, to: string): Promise<Totals> {
  const row = await db.getFirstAsync<{ debit: number | null; credit: number | null; count: number }>(
    `SELECT
       SUM(CASE WHEN kind='debit' THEN amount_paise ELSE 0 END) AS debit,
       SUM(CASE WHEN kind='credit' THEN amount_paise ELSE 0 END) AS credit,
       COUNT(*) AS count
     FROM transactions WHERE occurred_at BETWEEN ? AND ?`,
    from, to,
  );
  return { debit: row?.debit ?? 0, credit: row?.credit ?? 0, count: row?.count ?? 0 };
}

export interface CategoryTotal { category_id: number | null; name: string; icon: string; color: number; total: number; count: number }

export async function spendByCategory(db: SQLiteDatabase, from: string, to: string): Promise<CategoryTotal[]> {
  return db.getAllAsync<CategoryTotal>(
    `SELECT t.category_id, COALESCE(c.name,'Uncategorised') AS name, COALESCE(c.icon,'help-circle') AS icon,
            COALESCE(c.color, 7) AS color, SUM(t.amount_paise) AS total, COUNT(*) AS count
     FROM transactions t LEFT JOIN categories c ON c.id = t.category_id
     WHERE t.kind='debit' AND t.occurred_at BETWEEN ? AND ?
     GROUP BY t.category_id ORDER BY total DESC`,
    from, to,
  );
}

export interface MethodTotal { method: TxMethod; total: number; count: number }

export async function spendByMethod(db: SQLiteDatabase, from: string, to: string): Promise<MethodTotal[]> {
  return db.getAllAsync<MethodTotal>(
    `SELECT method, SUM(amount_paise) AS total, COUNT(*) AS count
     FROM transactions WHERE kind='debit' AND occurred_at BETWEEN ? AND ?
     GROUP BY method ORDER BY total DESC`,
    from, to,
  );
}

export interface AccountTotal { account_id: number | null; name: string; type: string; total: number; count: number }

export async function spendByAccount(db: SQLiteDatabase, from: string, to: string): Promise<AccountTotal[]> {
  return db.getAllAsync<AccountTotal>(
    `SELECT t.account_id, COALESCE(a.name,'No account') AS name, COALESCE(a.type,'cash') AS type,
            SUM(t.amount_paise) AS total, COUNT(*) AS count
     FROM transactions t LEFT JOIN accounts a ON a.id = t.account_id
     WHERE t.kind='debit' AND t.occurred_at BETWEEN ? AND ?
     GROUP BY t.account_id ORDER BY total DESC`,
    from, to,
  );
}

export interface MonthTotal { month: string; debit: number; credit: number }

export async function monthlyTotals(db: SQLiteDatabase, months: number): Promise<MonthTotal[]> {
  return db.getAllAsync<MonthTotal>(
    `SELECT substr(occurred_at,1,7) AS month,
            SUM(CASE WHEN kind='debit' THEN amount_paise ELSE 0 END) AS debit,
            SUM(CASE WHEN kind='credit' THEN amount_paise ELSE 0 END) AS credit
     FROM transactions
     WHERE occurred_at >= date('now', 'start of month', ?)
     GROUP BY month ORDER BY month`,
    `-${months - 1} months`,
  );
}

// ---------- Recurring ----------

export interface RecurringRow extends Recurring { account_name: string | null; category_name: string | null }

export async function listRecurring(db: SQLiteDatabase, activeOnly = false): Promise<RecurringRow[]> {
  return db.getAllAsync<RecurringRow>(
    `SELECT r.*, a.name AS account_name, c.name AS category_name
     FROM recurring r
     LEFT JOIN accounts a ON a.id = r.account_id
     LEFT JOIN categories c ON c.id = r.category_id
     ${activeOnly ? 'WHERE r.active = 1' : ''}
     ORDER BY r.active DESC, r.next_due ASC`,
  );
}

export async function getRecurring(db: SQLiteDatabase, id: number): Promise<RecurringRow | null> {
  return db.getFirstAsync<RecurringRow>(
    `SELECT r.*, a.name AS account_name, c.name AS category_name
     FROM recurring r LEFT JOIN accounts a ON a.id = r.account_id LEFT JOIN categories c ON c.id = r.category_id
     WHERE r.id = ?`,
    id,
  );
}

export type RecurringInput = Omit<Recurring, 'id'>;

export async function upsertRecurring(db: SQLiteDatabase, r: RecurringInput, id?: number): Promise<number> {
  if (id) {
    await db.runAsync(
      `UPDATE recurring SET name=?, kind=?, account_id=?, category_id=?, amount_paise=?, frequency=?, start_date=?,
         next_due=?, end_date=?, total_installments=?, paid_installments=?, merchant=?, active=? WHERE id=?`,
      r.name, r.kind, r.account_id, r.category_id, r.amount_paise, r.frequency, r.start_date,
      r.next_due, r.end_date, r.total_installments, r.paid_installments, r.merchant, r.active, id,
    );
    return id;
  }
  const res = await db.runAsync(
    `INSERT INTO recurring (name, kind, account_id, category_id, amount_paise, frequency, start_date, next_due,
       end_date, total_installments, paid_installments, merchant, active)
     VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?)`,
    r.name, r.kind, r.account_id, r.category_id, r.amount_paise, r.frequency, r.start_date, r.next_due,
    r.end_date, r.total_installments, r.paid_installments, r.merchant, r.active,
  );
  return res.lastInsertRowId;
}

export async function deleteRecurring(db: SQLiteDatabase, id: number): Promise<void> {
  await db.runAsync('DELETE FROM recurring WHERE id = ?', id);
}

/**
 * Records one payment for a recurring item: inserts a transaction dated `paidOn`,
 * bumps paid_installments, moves next_due forward, and deactivates when the plan completes.
 */
export async function markRecurringPaid(db: SQLiteDatabase, id: number, paidOn: string): Promise<number> {
  const r = await getRecurring(db, id);
  if (!r) throw new Error('Recurring item not found');
  let txId = 0;
  await db.withTransactionAsync(async () => {
    txId = await insertTransaction(db, {
      account_id: r.account_id,
      category_id: r.category_id,
      recurring_id: r.id,
      amount_paise: r.amount_paise,
      kind: 'debit',
      occurred_at: paidOn,
      merchant: r.merchant ?? r.name,
      note: `${r.name} (${r.kind})`,
      method: r.kind === 'emi' ? 'emi' : 'autopay',
      source: 'manual',
      ref_no: null,
      raw_text: null,
      dedupe_key: `rec:${r.id}:${r.next_due}`,
    });
    const paid = r.paid_installments + 1;
    const nextDue = advance(r.next_due, r.frequency);
    const finished =
      (r.total_installments != null && paid >= r.total_installments) ||
      (r.end_date != null && nextDue > r.end_date);
    await db.runAsync(
      'UPDATE recurring SET paid_installments=?, next_due=?, active=? WHERE id=?',
      paid, nextDue, finished ? 0 : 1, id,
    );
  });
  return txId;
}

/** Links an already-recorded transaction (e.g. parsed from SMS) to a recurring plan and advances it. */
export async function attachTransactionToRecurring(db: SQLiteDatabase, txId: number, recurringId: number): Promise<void> {
  const r = await getRecurring(db, recurringId);
  if (!r) return;
  await db.withTransactionAsync(async () => {
    await db.runAsync('UPDATE transactions SET recurring_id=? WHERE id=?', recurringId, txId);
    const paid = r.paid_installments + 1;
    const nextDue = advance(r.next_due, r.frequency);
    const finished =
      (r.total_installments != null && paid >= r.total_installments) ||
      (r.end_date != null && nextDue > r.end_date);
    await db.runAsync(
      'UPDATE recurring SET paid_installments=?, next_due=?, active=? WHERE id=?',
      paid, nextDue, finished ? 0 : 1, recurringId,
    );
  });
}

export async function upcomingDues(db: SQLiteDatabase, untilISO: string): Promise<RecurringRow[]> {
  return db.getAllAsync<RecurringRow>(
    `SELECT r.*, a.name AS account_name, c.name AS category_name
     FROM recurring r LEFT JOIN accounts a ON a.id = r.account_id LEFT JOIN categories c ON c.id = r.category_id
     WHERE r.active = 1 AND r.next_due <= ? ORDER BY r.next_due ASC`,
    untilISO,
  );
}

export async function monthlyCommitment(db: SQLiteDatabase): Promise<number> {
  const row = await db.getFirstAsync<{ total: number | null }>(
    `SELECT SUM(CASE frequency
        WHEN 'weekly' THEN amount_paise * 52.0 / 12
        WHEN 'monthly' THEN amount_paise
        WHEN 'quarterly' THEN amount_paise / 3.0
        WHEN 'yearly' THEN amount_paise / 12.0 END) AS total
     FROM recurring WHERE active = 1`,
  );
  return Math.round(row?.total ?? 0);
}
