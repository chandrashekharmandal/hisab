export type AccountType = 'bank' | 'credit_card' | 'upi' | 'wallet' | 'cash' | 'loan';
export type TxKind = 'debit' | 'credit';
export type TxMethod = 'upi' | 'card' | 'netbanking' | 'autopay' | 'emi' | 'cash' | 'atm' | 'other';
export type TxSource = 'manual' | 'sms' | 'import';
export type RecurringKind = 'emi' | 'autopay' | 'subscription';
export type Frequency = 'weekly' | 'monthly' | 'quarterly' | 'yearly';

export interface Account {
  id: number;
  name: string;
  type: AccountType;
  institution: string | null;
  last4: string | null;
  color: number;
  archived: number;
}

export interface Category {
  id: number;
  name: string;
  icon: string;
  color: number;
  sort: number;
}

export interface Recurring {
  id: number;
  name: string;
  kind: RecurringKind;
  account_id: number | null;
  category_id: number | null;
  amount_paise: number;
  frequency: Frequency;
  start_date: string;
  next_due: string;
  end_date: string | null;
  total_installments: number | null;
  paid_installments: number;
  merchant: string | null;
  active: number;
}

export interface Transaction {
  id: number;
  account_id: number | null;
  category_id: number | null;
  recurring_id: number | null;
  amount_paise: number;
  kind: TxKind;
  occurred_at: string;
  merchant: string | null;
  note: string | null;
  method: TxMethod;
  source: TxSource;
  ref_no: string | null;
  raw_text: string | null;
  dedupe_key: string | null;
}

/** Transaction joined with display fields. */
export interface TransactionRow extends Transaction {
  account_name: string | null;
  account_type: AccountType | null;
  category_name: string | null;
  category_icon: string | null;
  category_color: number | null;
}

export const ACCOUNT_TYPE_LABEL: Record<AccountType, string> = {
  bank: 'Bank account',
  credit_card: 'Credit card',
  upi: 'UPI app',
  wallet: 'Wallet',
  cash: 'Cash',
  loan: 'Loan',
};

export const METHOD_LABEL: Record<TxMethod, string> = {
  upi: 'UPI',
  card: 'Card',
  netbanking: 'Net banking',
  autopay: 'Autopay',
  emi: 'EMI',
  cash: 'Cash',
  atm: 'ATM',
  other: 'Other',
};

export const RECURRING_KIND_LABEL: Record<RecurringKind, string> = {
  emi: 'EMI',
  autopay: 'Autopay',
  subscription: 'Subscription',
};

export const FREQUENCY_LABEL: Record<Frequency, string> = {
  weekly: 'Weekly',
  monthly: 'Monthly',
  quarterly: 'Quarterly',
  yearly: 'Yearly',
};
