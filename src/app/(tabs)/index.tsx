import { addDays, addMonths, format, subMonths } from 'date-fns';
import { router } from 'expo-router';
import { useSQLiteContext } from 'expo-sqlite';
import { useState } from 'react';
import { Alert, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';

import { TxRow } from '@/components/tx-row';
import { Button, Card, Divider, EmptyState, IconButton, IconCircle, ListRow, Row, Screen, SectionHeader, StatTile, Txt } from '@/components/ui';
import { BarChart, BreakdownBars } from '@/components/ui/bar-chart';
import { seriesColor } from '@/constants/palette';
import { Spacing } from '@/constants/theme';
import * as repo from '@/db/repo';
import { useColorScheme } from '@/hooks/use-color-scheme';
import { bumpData, useLoader } from '@/hooks/use-data-version';
import { useTheme } from '@/hooks/use-theme';
import { monthRange, todayISO, toISO, formatDay } from '@/lib/dates';
import { formatINR, formatINRCompact } from '@/lib/money';
import { dueLabel, daysUntil } from '@/lib/recurring';

export default function HomeScreen() {
  const db = useSQLiteContext();
  const t = useTheme();
  const scheme = useColorScheme() === 'dark' ? 'dark' : 'light';
  const insets = useSafeAreaInsets();
  const [month, setMonth] = useState(new Date());
  const range = monthRange(month);
  const isCurrent = format(month, 'yyyy-MM') === format(new Date(), 'yyyy-MM');

  const { data } = useLoader(async () => {
    const [totals, byCat, byMethod, recent, dues, commitment, months] = await Promise.all([
      repo.totalsBetween(db, range.start, range.end),
      repo.spendByCategory(db, range.start, range.end),
      repo.spendByMethod(db, range.start, range.end),
      repo.listTransactions(db, { from: range.start, to: range.end, limit: 6 }),
      repo.upcomingDues(db, toISO(addDays(new Date(), 14))),
      repo.monthlyCommitment(db),
      repo.monthlyTotals(db, 6),
    ]);
    return { totals, byCat, byMethod, recent, dues, commitment, months };
  }, [range.start]);

  const bars = Array.from({ length: 6 }, (_, i) => {
    const d = subMonths(new Date(), 5 - i);
    const key = format(d, 'yyyy-MM');
    const m = data?.months.find((x) => x.month === key);
    return { label: format(d, 'MMM'), value: m?.debit ?? 0 };
  });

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
      <Row style={{ justifyContent: 'space-between' }}>
        <View>
          <Txt variant="caption" color="secondary">Hisab</Txt>
          <Txt variant="title">{format(month, 'MMMM yyyy')}</Txt>
        </View>
        <Row gap={0}>
          <IconButton icon="chevron-back" onPress={() => setMonth((m) => subMonths(m, 1))} />
          <IconButton icon="chevron-forward" onPress={() => setMonth((m) => addMonths(m, 1))} color={isCurrent ? t.textMuted : t.text} />
        </Row>
      </Row>

      <Row style={{ alignItems: 'stretch' }}>
        <StatTile label="Spent" value={formatINRCompact(data?.totals.debit ?? 0)} sub={`${data?.totals.count ?? 0} transactions`} />
        <StatTile label="Received" value={formatINRCompact(data?.totals.credit ?? 0)} tone="success" />
      </Row>
      <Row style={{ alignItems: 'stretch' }}>
        <StatTile label="Net" value={formatINRCompact((data?.totals.credit ?? 0) - (data?.totals.debit ?? 0))} tone={(data?.totals.credit ?? 0) - (data?.totals.debit ?? 0) < 0 ? 'danger' : 'success'} />
        <StatTile label="Monthly commitments" value={formatINRCompact(data?.commitment ?? 0)} sub="EMIs + autopay" />
      </Row>

      <Row>
        <Button title="Add" icon="add" onPress={() => router.push({ pathname: '/transaction/[id]', params: { id: 'new' } })} style={{ flex: 1 }} />
        <Button title="Import SMS" icon="chatbox-ellipses-outline" variant="secondary" onPress={() => router.push('/import')} style={{ flex: 1 }} />
      </Row>

      {data?.dues.length ? (
        <>
          <SectionHeader title="Due soon" action="See all" onAction={() => router.push('/recurring')} />
          <Card>
            {data.dues.map((r, i) => {
              const overdue = daysUntil(r.next_due) < 0;
              return (
                <View key={r.id}>
                  {i > 0 ? <Divider /> : null}
                  <ListRow
                    left={<IconCircle icon={r.kind === 'emi' ? 'card' : 'repeat'} color={overdue ? t.danger : t.warning} />}
                    title={r.name}
                    subtitle={`${dueLabel(r.next_due)} · ${formatDay(r.next_due)}${r.account_name ? ` · ${r.account_name}` : ''}`}
                    right={<Txt>{formatINR(r.amount_paise)}</Txt>}
                    onPress={() => router.push({ pathname: '/recurring/[id]', params: { id: String(r.id) } })}
                  />
                  <Button title="Mark paid" variant="secondary" onPress={() => markPaid(r.id, r.name)} style={{ paddingVertical: 8 }} />
                </View>
              );
            })}
          </Card>
        </>
      ) : null}

      <SectionHeader title="Last 6 months" />
      <Card>
        <BarChart bars={bars} color={t.accent} />
      </Card>

      <SectionHeader title="By category" />
      <Card>
        {data?.byCat.length ? (
          <BreakdownBars
            rows={data.byCat.slice(0, 8).map((c) => ({
              label: c.name,
              value: c.total,
              color: seriesColor(c.color, scheme),
              onPress: () => router.push({ pathname: '/transactions', params: { categoryId: String(c.category_id ?? ''), from: range.start, to: range.end } }),
            }))}
          />
        ) : (
          <Txt color="muted">No spending recorded this month.</Txt>
        )}
      </Card>

      {data?.byMethod.length ? (
        <>
          <SectionHeader title="By payment method" />
          <Card>
            <BreakdownBars
              rows={data.byMethod.map((m, i) => ({
                label: { upi: 'UPI', card: 'Card', netbanking: 'Net banking', autopay: 'Autopay', emi: 'EMI', cash: 'Cash', atm: 'ATM', other: 'Other' }[m.method],
                value: m.total,
                color: seriesColor(i, scheme),
              }))}
            />
          </Card>
        </>
      ) : null}

      <SectionHeader title="Recent" action="See all" onAction={() => router.push('/transactions')} />
      <Card>
        {data?.recent.length ? (
          data.recent.map((tx, i) => (
            <View key={tx.id}>
              {i > 0 ? <Divider /> : null}
              <TxRow tx={tx} />
            </View>
          ))
        ) : (
          <EmptyState
            icon="receipt-outline"
            title="Nothing yet"
            body="Add a purchase manually or paste your bank SMS alerts to import them."
          />
        )}
      </Card>
    </Screen>
  );
}
