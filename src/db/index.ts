import type { SQLiteDatabase } from 'expo-sqlite';

import { MIGRATIONS, SCHEMA_VERSION } from './schema';

export const DB_NAME = 'hisab.db';

export async function migrate(db: SQLiteDatabase): Promise<void> {
  const row = await db.getFirstAsync<{ user_version: number }>('PRAGMA user_version');
  let current = row?.user_version ?? 0;
  while (current < SCHEMA_VERSION) {
    const next = current + 1;
    const sql = MIGRATIONS[next];
    if (!sql) throw new Error(`Missing migration ${next}`);
    await db.execAsync(sql);
    await db.execAsync(`PRAGMA user_version = ${next}`);
    current = next;
  }
  await db.execAsync('PRAGMA foreign_keys = ON');
}
