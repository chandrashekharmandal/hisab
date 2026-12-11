import { router } from 'expo-router';
import { useSQLiteContext } from 'expo-sqlite';
import { Alert, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';

import { Button, Card, Divider, EmptyState, IconCircle, ListRow, Pill, Row, Screen, SectionHeader, StatTile, Txt } from '@/components/ui';
import { Spacing } from '@/constants/theme';
import * as repo from '@/db/repo';
import { FREQUENCY_LABEL, RECURRING_KIND_LABEL } from '@/db/types';
import { bumpData, useLoader } from '@/hooks/use-data-version';
import { useTheme } from '@/hooks/use-theme';
import { formatDay, todayISO } from '@/lib/dates';
import { formatINR, formatINRCompact } from '@/lib/money';
import { daysUntil, dueLabel, remainingAmount, remainingInstallments } from '@/lib/recurring';

export default function RecurringScreen() {
  const db = useSQLiteContext();
  const t = useTheme();
  const insets = useSafeAreaInsets();
  const { data } = useLoader(async () => {
    const [items, commitment] = await Promise.all([repo.listRecurring(db), repo.monthlyCommitment(db)]);
    return { items, commitment };
  });

  const active = data?.items.filter((r) => r.active) ?? [];
  const inactive = data?.items.filter((r) => !r.active) ?? [];
  const emiOutstanding = active.reduce((a, r) => a + (remainingAmount(r) ?? 0), 0);

  const markPaid = (id: number, name: string) => {
    Alert.alert('Mark as paid?', `Record this payment for ${name} dated today.`, [
      { text: 'Cancel', style: 'cancel' },
      {
        text: 'Mark paid',
        onPress: async () => {
          await repo.markRecurringPaid(db, id, todayISO());
          bumpData();
        },
      },
    ]);
  };

  return (
    <Screen style={{ paddingTop: insets.top + Spacing.two }}>
      <Txt variant="title">EMI & Autopay</Txt>
      <Row style={{ alignItems: 'stretch' }}>
        <StatTile label="Per month" value={formatINRCompact(data?.commitment ?? 0)} sub={`${active.length} active`} />
        <StatTile label="EMI outstanding" value={formatINRCompact(emiOutstanding)} sub="remaining instalments" />
      </Row>
      <Button title="Add EMI / autopay / subscription" icon="add" onPress={() => router.push({ pathname: '/recurring/[id]', params: { id: 'new' } })} />

      <SectionHeader title="Active" />
      <Card>
        {active.length ? (
          active.map((r, i) => {
            const days = daysUntil(r.next_due);
            const tone = days < 0 ? 'danger' : days <= 3 ? 'warning' : 'neutral';
            const rem = remainingInstallments(r);
            return (
              <View key={r.id}>
                {i > 0 ? <Divider /> : null}
                <ListRow
                  left={<IconCircle icon={r.kind === 'emi' ? 'card' : r.kind === 'subscription' ? 'play-circle' : 'repeat'} color={days < 0 ? t.danger : t.accent} />}
                  title={r.name}
                  subtitle={`${RECURRING_KIND_LABEL[r.kind]} · ${FREQUENCY_LABEL[r.frequency]}${r.account_name ? ` · ${r.account_name}` : ''}${rem != null ? ` · ${r.paid_installments}/${r.total_installments} paid` : ''}`}
                  right={<Txt>{formatINR(r.amount_paise)}</Txt>}
                  rightSub={formatDay(r.next_due)}
                  onPress={() => router.push({ pathname: '/recurring/[id]', params: { id: String(r.id) } })}
                />
                <Row style={{ justifyContent: 'space-between', paddingBottom: Spacing.one }}>
                  <Pill text={dueLabel(r.next_due)} tone={tone} />
                  <Button title="Mark paid" variant="secondary" onPress={() => markPaid(r.id, r.name)} style={{ paddingVertical: 6, paddingHorizontal: 12 }} />
                </Row>
              </View>
            );
          })
        ) : (
          <EmptyState icon="repeat-outline" title="No recurring payments" body="Track loan EMIs, UPI autopay mandates and subscriptions so you always know what's due." />
        )}
      </Card>

      {inactive.length ? (
        <>
          <SectionHeader title="Completed / paused" />
          <Card>
            {inactive.map((r, i) => (
              <View key={r.id}>
                {i > 0 ? <Divider /> : null}
                <ListRow
                  left={<IconCircle icon="checkmark-done" color={t.textMuted} />}
                  title={r.name}
                  subtitle={`${RECURRING_KIND_LABEL[r.kind]} · ${r.paid_installments} paid`}
                  right={<Txt color="muted">{formatINR(r.amount_paise)}</Txt>}
                  onPress={() => router.push({ pathname: '/recurring/[id]', params: { id: String(r.id) } })}
                />
              </View>
            ))}
          </Card>
        </>
      ) : null}
    </Screen>
  );
}
