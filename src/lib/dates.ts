import { addMonths, addWeeks, addYears, format, parse, isValid, startOfMonth, endOfMonth } from 'date-fns';

export const ISO = 'yyyy-MM-dd';

export function todayISO(): string {
  return format(new Date(), ISO);
}

export function toISO(d: Date): string {
  return format(d, ISO);
}

export function fromISO(s: string): Date {
  return parse(s, ISO, new Date());
}

export function monthRange(d: Date): { start: string; end: string } {
  return { start: toISO(startOfMonth(d)), end: toISO(endOfMonth(d)) };
}

export function formatDay(iso: string): string {
  const d = fromISO(iso);
  return isValid(d) ? format(d, 'd MMM') : iso;
}

export function formatDayFull(iso: string): string {
  const d = fromISO(iso);
  return isValid(d) ? format(d, 'EEE, d MMM yyyy') : iso;
}

export function formatMonth(iso: string): string {
  const d = fromISO(iso);
  return isValid(d) ? format(d, 'MMM yyyy') : iso;
}

export type Frequency = 'weekly' | 'monthly' | 'quarterly' | 'yearly';

export function advance(iso: string, freq: Frequency): string {
  const d = fromISO(iso);
  switch (freq) {
    case 'weekly':
      return toISO(addWeeks(d, 1));
    case 'monthly':
      return toISO(addMonths(d, 1));
    case 'quarterly':
      return toISO(addMonths(d, 3));
    case 'yearly':
      return toISO(addYears(d, 1));
  }
}

/** Parses the many date formats found in Indian bank SMS. Returns ISO or null. */
export function parseLooseDate(raw: string): string | null {
  const s = raw.trim().replace(/(\d)(st|nd|rd|th)/gi, '$1');
  const candidates = [
    'dd-MM-yy', 'dd/MM/yy', 'dd-MM-yyyy', 'dd/MM/yyyy', 'dd.MM.yy', 'dd.MM.yyyy',
    'ddMMMyy', 'ddMMMyyyy', 'dd-MMM-yy', 'dd-MMM-yyyy', 'dd MMM yy', 'dd MMM yyyy', 'dd MMM',
    'yyyy-MM-dd', 'MMM dd, yyyy', 'dd/MMM/yy', 'dd/MMM/yyyy',
  ];
  for (const fmt of candidates) {
    const d = parse(s, fmt, new Date());
    if (isValid(d) && d.getFullYear() > 2000 && d.getFullYear() < 2100) return toISO(d);
  }
  return null;
}
