/** Amounts are stored as integer paise to avoid float drift. */
export function toPaise(input: string | number): number {
  const n = typeof input === 'number' ? input : Number(String(input).replace(/[^\d.-]/g, ''));
  if (!Number.isFinite(n)) return 0;
  return Math.round(n * 100);
}

export function fromPaise(paise: number): number {
  return paise / 100;
}

const inr = new Intl.NumberFormat('en-IN', {
  style: 'currency',
  currency: 'INR',
  maximumFractionDigits: 2,
  minimumFractionDigits: 0,
});

export function formatINR(paise: number, opts?: { sign?: boolean }): string {
  const value = fromPaise(Math.abs(paise));
  const base = inr.format(value);
  if (opts?.sign) return (paise < 0 ? '-' : '+') + base;
  return base;
}

/** Compact: ₹1.2L, ₹45K */
export function formatINRCompact(paise: number): string {
  const v = Math.abs(fromPaise(paise));
  if (v >= 1_00_00_000) return `₹${(v / 1_00_00_000).toFixed(2)}Cr`;
  if (v >= 1_00_000) return `₹${(v / 1_00_000).toFixed(2)}L`;
  if (v >= 1_000) return `₹${(v / 1_000).toFixed(1)}K`;
  return formatINR(paise);
}
