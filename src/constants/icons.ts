import type { IconName } from '@/components/ui';
import type { AccountType } from '@/db/types';

export const ACCOUNT_ICON: Record<AccountType, IconName> = {
  bank: 'business',
  credit_card: 'card',
  upi: 'phone-portrait',
  wallet: 'wallet',
  cash: 'cash',
  loan: 'document-text',
};
