import { router } from 'expo-router';

import { IconCircle, ListRow, Txt, type IconName } from '@/components/ui';
import { seriesColor } from '@/constants/palette';
import type { TransactionRow } from '@/db/types';
import { METHOD_LABEL } from '@/db/types';
import { useColorScheme } from '@/hooks/use-color-scheme';
import { formatDay } from '@/lib/dates';
import { formatINR } from '@/lib/money';

export function TxRow({ tx, showDate = true }: { tx: TransactionRow; showDate?: boolean }) {
  const scheme = useColorScheme() === 'dark' ? 'dark' : 'light';
  const color = seriesColor(tx.category_color ?? 7, scheme);
  const icon = (tx.category_icon ?? 'help-circle') as IconName;
  const sub = [tx.account_name, METHOD_LABEL[tx.method], tx.category_name].filter(Boolean).join(' · ');
  return (
    <ListRow
      left={<IconCircle icon={icon} color={color} />}
      title={tx.merchant || tx.note || tx.category_name || 'Transaction'}
      subtitle={sub}
      right={
        <Txt color={tx.kind === 'credit' ? 'success' : 'primary'}>
          {tx.kind === 'credit' ? '+' : '−'}{formatINR(tx.amount_paise)}
        </Txt>
      }
      rightSub={showDate ? formatDay(tx.occurred_at) : undefined}
      onPress={() => router.push({ pathname: '/transaction/[id]', params: { id: String(tx.id) } })}
    />
  );
}
