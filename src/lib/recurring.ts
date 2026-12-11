import { differenceInCalendarDays } from 'date-fns';

import type { Recurring } from '@/db/types';
import { fromISO } from './dates';

export function daysUntil(iso: string, from = new Date()): number {
  return differenceInCalendarDays(fromISO(iso), from);
}

export function dueLabel(iso: string): string {
  const d = daysUntil(iso);
  if (d < 0) return `${Math.abs(d)}d overdue`;
  if (d === 0) return 'Due today';
  if (d === 1) return 'Due tomorrow';
  return `Due in ${d}d`;
}

export function remainingInstallments(r: Pick<Recurring, 'total_installments' | 'paid_installments'>): number | null {
  if (r.total_installments == null) return null;
  return Math.max(0, r.total_installments - r.paid_installments);
}

export function remainingAmount(r: Pick<Recurring, 'total_installments' | 'paid_installments' | 'amount_paise'>): number | null {
  const n = remainingInstallments(r);
  return n == null ? null : n * r.amount_paise;
}
