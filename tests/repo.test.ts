// Exercises db/repo.ts against node:sqlite with a tiny expo-sqlite-compatible shim.
import { DatabaseSync } from 'node:sqlite';
import { migrate } from '../src/db';
import * as repo from '../src/db/repo';
import { parseMessage, guessCategory } from '../src/lib/smsParser';

const raw = new DatabaseSync(':memory:');
const db = {
  async execAsync(sql: string) { raw.exec(sql); },
  async runAsync(sql: string, ...params: unknown[]) {
    const r = raw.prepare(sql).run(...(params as never[]));
    return { lastInsertRowId: Number(r.lastInsertRowid), changes: Number(r.changes) };
  },
  async getFirstAsync(sql: string, ...params: unknown[]) { return raw.prepare(sql).get(...(params as never[])) ?? null; },
  async getAllAsync(sql: string, ...params: unknown[]) { return raw.prepare(sql).all(...(params as never[])); },
  async withTransactionAsync(fn: () => Promise<void>) { raw.exec('BEGIN'); try { await fn(); raw.exec('COMMIT'); } catch (e) { raw.exec('ROLLBACK'); throw e; } },
} as unknown as import('expo-sqlite').SQLiteDatabase;

(async () => {
  await migrate(db);
  await migrate(db); // idempotent
  const cats = await repo.listCategories(db);
  console.log('categories', cats.length);
  const acc = await repo.upsertAccount(db, { name: 'HDFC Savings', type: 'bank', institution: 'HDFC Bank', last4: '1234', color: 0 });
  console.log('account', acc, (await repo.findAccountByLast4(db, '1234'))?.name);
  const p = parseMessage('Rs 199.00 has been debited from your account XX1234 for NETFLIX via UPI-Autopay on 07-11-26. Ref 112233445566')!;
  const recId = await repo.upsertRecurring(db, { name: 'Netflix', kind: 'subscription', account_id: acc, category_id: guessCategory(p, cats), amount_paise: 19900, frequency: 'monthly', start_date: '2026-10-07', next_due: '2026-11-07', end_date: null, total_installments: null, paid_installments: 1, merchant: 'NETFLIX', active: 1 });
  const emiId = await repo.upsertRecurring(db, { name: 'Car loan', kind: 'emi', account_id: acc, category_id: null, amount_paise: 500000, frequency: 'monthly', start_date: '2026-09-05', next_due: '2026-11-05', end_date: null, total_installments: 3, paid_installments: 2, merchant: 'BAJAJ', active: 1 });
  const txId = await repo.insertTransactionIfNew(db, { account_id: acc, category_id: guessCategory(p, cats), recurring_id: null, amount_paise: p.amountPaise, kind: p.kind, occurred_at: p.date, merchant: p.merchant, note: null, method: p.method, source: 'sms', ref_no: p.refNo, raw_text: p.raw, dedupe_key: p.dedupeKey });
  const dup = await repo.insertTransactionIfNew(db, { account_id: acc, category_id: null, recurring_id: null, amount_paise: p.amountPaise, kind: p.kind, occurred_at: p.date, merchant: p.merchant, note: null, method: p.method, source: 'sms', ref_no: p.refNo, raw_text: p.raw, dedupe_key: p.dedupeKey });
  console.log('tx', txId, 'dup', dup);
  await repo.attachTransactionToRecurring(db, txId!, recId);
  console.log('netflix next_due', (await repo.getRecurring(db, recId))?.next_due);
  const paidTx = await repo.markRecurringPaid(db, emiId, '2026-11-08');
  const emi = await repo.getRecurring(db, emiId);
  console.log('emi paid tx', paidTx, 'paid', emi?.paid_installments, 'active', emi?.active, 'next', emi?.next_due);
  await repo.insertTransaction(db, { account_id: acc, category_id: cats[0].id, recurring_id: null, amount_paise: 25000, kind: 'debit', occurred_at: '2026-11-08', merchant: 'Zomato', note: null, method: 'upi', source: 'manual', ref_no: null, raw_text: null, dedupe_key: null });
  await repo.insertTransaction(db, { account_id: acc, category_id: null, recurring_id: null, amount_paise: 8500000, kind: 'credit', occurred_at: '2026-11-01', merchant: 'Salary', note: null, method: 'netbanking', source: 'manual', ref_no: null, raw_text: null, dedupe_key: null });
  console.log('list', (await repo.listTransactions(db, { search: 'zom' })).map((t) => `${t.merchant}:${t.category_name}:${t.account_name}`));
  console.log('totals', await repo.totalsBetween(db, '2026-11-01', '2026-11-30'));
  console.log('byCat', (await repo.spendByCategory(db, '2026-11-01', '2026-11-30')).map((c) => `${c.name}=${c.total}`));
  console.log('byMethod', await repo.spendByMethod(db, '2026-11-01', '2026-11-30'));
  console.log('byAccount', await repo.spendByAccount(db, '2026-11-01', '2026-11-30'));
  console.log('monthly', await repo.monthlyTotals(db, 6));
  console.log('dues', (await repo.upcomingDues(db, '2026-12-31')).map((r) => `${r.name}@${r.next_due}`));
  console.log('commitment', await repo.monthlyCommitment(db));
  const t = (await repo.listTransactions(db))[0];
  await repo.updateTransaction(db, t.id, { ...t, merchant: 'Edited' });
  console.log('updated', (await repo.getTransaction(db, t.id))?.merchant);
  await repo.deleteTransaction(db, t.id);
  await repo.deleteRecurring(db, recId);
  await repo.deleteAccount(db, acc);
  console.log('after delete', (await repo.listTransactions(db)).length, (await repo.listRecurring(db)).length, (await repo.listAccounts(db)).length);
  console.log('ALL REPO TESTS PASSED');
})().catch((e) => { console.error('FAILED', e); process.exit(1); });
