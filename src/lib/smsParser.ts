import type { TxKind, TxMethod } from '@/db/types';
import { parseLooseDate, todayISO } from './dates';
import { toPaise } from './money';

export interface ParsedMessage {
  raw: string;
  amountPaise: number;
  kind: TxKind;
  method: TxMethod;
  merchant: string | null;
  last4: string | null;
  bank: string | null;
  date: string;
  refNo: string | null;
  dedupeKey: string;
  confidence: 'high' | 'medium' | 'low';
}

const BANKS: [RegExp, string][] = [
  [/hdfc/i, 'HDFC Bank'],
  [/\bsbi\b|state bank/i, 'SBI'],
  [/icici/i, 'ICICI Bank'],
  [/axis/i, 'Axis Bank'],
  [/kotak/i, 'Kotak'],
  [/\byes\s?bank/i, 'Yes Bank'],
  [/idfc/i, 'IDFC First'],
  [/indusind/i, 'IndusInd'],
  [/\bpnb\b|punjab national/i, 'PNB'],
  [/\bbob\b|bank of baroda/i, 'Bank of Baroda'],
  [/federal/i, 'Federal Bank'],
  [/canara/i, 'Canara Bank'],
  [/union bank/i, 'Union Bank'],
  [/\bau\s?(small|bank)/i, 'AU Bank'],
  [/\bsbi card|sbicard/i, 'SBI Card'],
  [/amex|american express/i, 'Amex'],
  [/onecard/i, 'OneCard'],
  [/slice/i, 'Slice'],
  [/paytm/i, 'Paytm'],
  [/phonepe/i, 'PhonePe'],
  [/gpay|google pay/i, 'Google Pay'],
  [/amazon pay/i, 'Amazon Pay'],
  [/cred\b/i, 'CRED'],
];

const AMOUNT_RE = /(?:rs\.?|inr|₹|rupees)\s*:?\s*([\d,]+(?:\.\d{1,2})?)/i;
const AMOUNT_FALLBACK_RE = /(?:debited|credited|spent|paid|sent|received|withdrawn)\s+(?:by|for|with|of)?\s*(?:rs\.?|inr|₹)?\s*([\d,]+(?:\.\d{1,2})?)/i;
const AMOUNT_TRAILING_RE = /([\d,]+(?:\.\d{1,2})?)\s*(?:rs\.?|inr|₹)/i;

const DEBIT_WORDS = /\b(debited|debit|spent|sent|paid|payment of|withdrawn|purchase|txn of|charged|deducted)\b/i;
const CREDIT_WORDS = /\b(credited|credit|received|refund(ed)?|cashback|deposited|reversed|reversal)\b/i;

const LAST4_RE = /(?:a\/c|acct|account|ac|card|a\/c no\.?|acc)\s*(?:no\.?|number)?\s*[:\-]?\s*(?:[x*]+\s?)*(\d{3,6})\b/i;
const LAST4_ALT_RE = /\b(?:x{2,}|\*{2,})(\d{3,6})\b/i;

const DATE_RE = /\b(\d{1,2}[-/.]\d{1,2}[-/.]\d{2,4}|\d{1,2}[-/ ]?(?:jan|feb|mar|apr|may|jun|jul|aug|sep|sept|oct|nov|dec)[a-z]*[-/ ]?\d{2,4}|\d{4}-\d{2}-\d{2})\b/i;

const REF_RE = /(?:upi\s*[:#](?=\s*\d)|upi\s*ref(?:erence)?(?:\s*no)?\.?|ref(?:erence)?(?:\s*no)?\.?|refno|utr|txn\s*(?:id|no)?|transaction\s*id|rrn)\s*[:#.\-]?\s*([A-Za-z0-9]{6,})/i;

// Consumes only the preposition; the name sits in a lookahead so overlapping candidates are all visited.
const MERCHANT_PREP_RE =
  /\b(?:trf to|transfer to|towards|to|at|for|info|by|from)\s*[:\-]?\s*(?=(?:vpa\s+)?([A-Za-z0-9][A-Za-z0-9@._&'\-\s]{1,60}?)(?:\s+(?:on|dt|dated|ref|upi|via|using|refno|txn|rrn|avl|avail|bal|not you|has been|is|was)\b|\.(?:\s|$)|[,;:()]|$))/gi;
const MERCHANT_CREDITED_RE = /\b([A-Za-z0-9][A-Za-z0-9@._&'\-\s]{1,60}?)\s+credited\b/i;
const NAME_REJECT_RE = /^(?:on|dt|dated|date|ref|upi|via|using|your|the|a|an|rs|inr|₹|loan|imps|neft|rtgs|atm|dispute|help|queries|query|assistance|details|more|info|support|call)\b|\b(?:a\/c|ac|acct|account|card|a\/c no)\b|^[x*]*\d+$/i;

function clean(s: string): string {
  return s.replace(/\s+/g, ' ').trim();
}

function detectMethod(text: string): TxMethod {
  if (/autopay|auto-pay|auto pay|e-?mandate|standing instruction|\bnach\b|\bsi\b|recurring/i.test(text)) return 'autopay';
  if (/\bemi\b|loan a\/?c|instalment|installment/i.test(text)) return 'emi';
  if (/\batm\b|cash withdrawal|withdrawn/i.test(text)) return 'atm';
  if (/\bupi\b|vpa|@[a-z]{2,}|\bsent\b/i.test(text)) return 'upi';
  if (/\b(credit|debit)?\s?card\b|pos\b|ecom/i.test(text)) return 'card';
  if (/\bneft\b|\bimps\b|\brtgs\b|net ?banking/i.test(text)) return 'netbanking';
  return 'other';
}

function detectKind(text: string): TxKind | null {
  const d = text.search(DEBIT_WORDS);
  const c = text.search(CREDIT_WORDS);
  if (d === -1 && c === -1) return null;
  if (d === -1) return 'credit';
  if (c === -1) return 'debit';
  return d < c ? 'debit' : 'credit';
}

function cleanName(raw: string): string | null {
  let name = clean(raw).replace(/^(vpa|a\/c linked to vpa)\s+/i, '').replace(/[.\-\s]+$/, '');
  name = name.replace(/\s+(?:a\/c|ac|acct|account|card)\b.*$/i, '').trim();
  if (name.length < 2 || NAME_REJECT_RE.test(name)) return null;
  return name;
}

function detectMerchant(text: string, kind: TxKind): string | null {
  const candidates: string[] = [];
  for (const m of text.matchAll(MERCHANT_PREP_RE)) {
    const n = m[1] && cleanName(m[1]);
    if (n) candidates.push(n);
  }
  const credited = text.match(MERCHANT_CREDITED_RE);
  const creditedName = credited?.[1] ? cleanName(credited[1]) : null;
  if (kind === 'credit') {
    // Credits: prefer "from X" / "by X" style payer names, then "X credited".
    return candidates[0] ?? creditedName ?? null;
  }
  // Debits: prefer a VPA/merchant after a preposition, then ICICI-style "; MERCHANT credited".
  return candidates.find((c) => c.includes('@')) ?? creditedName ?? candidates[0] ?? null;
}

/** Parses a single bank/UPI SMS or app notification. Returns null if no amount is found. */
export function parseMessage(rawInput: string): ParsedMessage | null {
  const raw = rawInput.trim();
  const text = clean(raw);
  if (!text) return null;

  const amountMatch = text.match(AMOUNT_RE) ?? text.match(AMOUNT_FALLBACK_RE) ?? text.match(AMOUNT_TRAILING_RE);
  if (!amountMatch) return null;
  const amountPaise = toPaise(amountMatch[1]);
  if (amountPaise <= 0) return null;

  const kind = detectKind(text) ?? 'debit';
  const method = detectMethod(text);
  const textNoAmount = text.replace(amountMatch[0], ' ').replace(/\ba\/c\s+linked\s+to\s+/i, '');
  const merchant = detectMerchant(textNoAmount, kind);

  const last4Match = text.match(LAST4_RE) ?? text.match(LAST4_ALT_RE);
  const last4 = last4Match ? last4Match[1].slice(-4) : null;

  const bank = BANKS.find(([re]) => re.test(text))?.[1] ?? null;

  const dateMatch = text.match(DATE_RE);
  const date = (dateMatch && parseLooseDate(dateMatch[1])) || todayISO();

  const refMatch = text.match(REF_RE);
  const refNo = refMatch ? refMatch[1] : null;

  const dedupeKey = refNo
    ? `ref:${refNo.toLowerCase()}:${amountPaise}`
    : `tx:${date}:${amountPaise}:${last4 ?? ''}:${(merchant ?? '').toLowerCase().slice(0, 20)}`;

  const score = [detectKind(text) !== null, !!merchant, !!last4, !!dateMatch, !!refNo].filter(Boolean).length;
  const confidence = score >= 4 ? 'high' : score >= 2 ? 'medium' : 'low';

  return { raw, amountPaise, kind, method, merchant, last4, bank, date, refNo, dedupeKey, confidence };
}

/**
 * Splits pasted text into candidate messages. Blank lines separate messages; if the
 * paste has no blank lines, each line is treated as a message. Blocks without an
 * amount are dropped.
 */
export function parseMany(pasted: string): ParsedMessage[] {
  const normalised = pasted.replace(/\r\n/g, '\n');
  const blocks = /\n\s*\n/.test(normalised) ? normalised.split(/\n\s*\n/) : normalised.split('\n');
  const out: ParsedMessage[] = [];
  const seen = new Set<string>();
  for (const block of blocks) {
    const p = parseMessage(block);
    if (p && !seen.has(p.dedupeKey)) {
      seen.add(p.dedupeKey);
      out.push(p);
    }
  }
  return out;
}

/** Suggests a category id by keyword matching merchant/raw text against category names. */
export function guessCategory(
  p: ParsedMessage,
  categories: { id: number; name: string }[],
): number | null {
  const byName = (n: string) => categories.find((c) => c.name.toLowerCase().startsWith(n))?.id ?? null;
  const hay = `${p.merchant ?? ''} ${p.raw}`.toLowerCase();
  if (p.kind === 'credit') return byName('income');
  if (p.method === 'emi') return byName('emi');
  if (/swiggy|zomato|dominos|pizza|restaurant|cafe|starbucks|mcdonald|kfc|burger|dine|eat/.test(hay)) return byName('food');
  if (/bigbasket|blinkit|zepto|instamart|grofers|dmart|grocer|supermarket|reliance fresh|more\b/.test(hay)) return byName('groceries');
  if (/amazon|flipkart|myntra|ajio|meesho|nykaa|croma|shop|store|mall|ikea|decathlon/.test(hay)) return byName('shopping');
  if (/uber|ola|rapido|metro|irctc|redbus|petrol|fuel|hpcl|bpcl|indian oil|fastag|parking/.test(hay)) return byName('transport');
  if (/electric|bescom|tata power|adani|airtel|jio|vodafone|vi\b|bsnl|broadband|gas|water|bill|recharge|postpaid/.test(hay)) return byName('bills');
  if (/rent|maintenance|society|housing|nobroker/.test(hay)) return byName('rent');
  if (/netflix|spotify|prime|hotstar|youtube|apple|google play|icloud|subscription|chatgpt|openai|anthropic/.test(hay)) return byName('subscriptions');
  if (/pharm|apollo|medplus|1mg|hospital|clinic|doctor|lab|diagnos|practo/.test(hay)) return byName('health');
  if (/bookmyshow|pvr|inox|movie|cinema|game|steam|playstation/.test(hay)) return byName('entertainment');
  if (/makemytrip|goibibo|indigo|air india|vistara|akasa|hotel|oyo|airbnb|cleartrip|ixigo/.test(hay)) return byName('travel');
  if (p.method === 'netbanking' || /imps|neft|rtgs|transfer/.test(hay)) return byName('transfers');
  return null;
}
