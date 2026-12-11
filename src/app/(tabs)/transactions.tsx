import { Ionicons } from '@expo/vector-icons';
import { router, useLocalSearchParams } from 'expo-router';
import { useSQLiteContext } from 'expo-sqlite';
import { useMemo, useState } from 'react';
import { Pressable, SectionList, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';

import { TxRow } from '@/components/tx-row';
import { Chips, Divider, EmptyState, Input, Loading, Row, Txt } from '@/components/ui';
import { Spacing } from '@/constants/theme';
import * as repo from '@/db/repo';
import type { TransactionRow, TxKind, TxMethod } from '@/db/types';
import { useLoader } from '@/hooks/use-data-version';
import { useTheme } from '@/hooks/use-theme';
import { formatDayFull } from '@/lib/dates';
import { formatINR } from '@/lib/money';

type KindFilter = 'all' | TxKind;
type MethodFilter = 'all' | TxMethod;

export default function TransactionsScreen() {
  const db = useSQLiteContext();
  const t = useTheme();
  const insets = useSafeAreaInsets();
  const params = useLocalSearchParams<{ categoryId?: string; from?: string; to?: string }>();
  const [search, setSearch] = useState('');
  const [kind, setKind] = useState<KindFilter>('all');
  const [method, setMethod] = useState<MethodFilter>('all');
  const categoryId = params.categoryId ? Number(params.categoryId) : undefined;

  const { data, loading } = useLoader(
    () =>
      repo.listTransactions(db, {
        search: search || undefined,
        kind: kind === 'all' ? undefined : kind,
        method: method === 'all' ? undefined : method,
        categoryId,
        from: params.from,
        to: params.to,
        limit: 500,
      }),
    [search, kind, method, categoryId, params.from, params.to],
  );

  const sections = useMemo(() => {
    const map = new Map<string, TransactionRow[]>();
    for (const tx of data ?? []) {
      const arr = map.get(tx.occurred_at) ?? [];
      arr.push(tx);
      map.set(tx.occurred_at, arr);
    }
    return [...map.entries()].map(([date, items]) => ({
      title: date,
      total: items.reduce((a, x) => a + (x.kind === 'debit' ? x.amount_paise : 0), 0),
      data: items,
    }));
  }, [data]);

  const filtered = Boolean(categoryId || params.from);

  return (
    <View style={{ flex: 1, backgroundColor: t.background, paddingTop: insets.top }}>
      <View style={{ paddingHorizontal: Spacing.three, gap: Spacing.two, paddingBottom: Spacing.two }}>
        <Row style={{ justifyContent: 'space-between' }}>
          <Txt variant="title">Transactions</Txt>
          {filtered ? (
            <Pressable onPress={() => router.setParams({ categoryId: '', from: '', to: '' })}>
              <Txt variant="caption" color="accent">Clear filter</Txt>
            </Pressable>
          ) : null}
        </Row>
        <Input placeholder="Search merchant, note, ref…" value={search} onChangeText={setSearch} autoCorrect={false} />
        <Chips<KindFilter>
          value={kind}
          onChange={setKind}
          options={[
            { value: 'all', label: 'All' },
            { value: 'debit', label: 'Spent' },
            { value: 'credit', label: 'Received' },
          ]}
        />
        <Chips<MethodFilter>
          value={method}
          onChange={setMethod}
          options={[
            { value: 'all', label: 'Any method' },
            { value: 'upi', label: 'UPI' },
            { value: 'card', label: 'Card' },
            { value: 'autopay', label: 'Autopay' },
            { value: 'emi', label: 'EMI' },
            { value: 'netbanking', label: 'Net banking' },
            { value: 'cash', label: 'Cash' },
            { value: 'atm', label: 'ATM' },
          ]}
        />
      </View>

      {loading && !data ? (
        <Loading />
      ) : (
        <SectionList
          sections={sections}
          keyExtractor={(item) => String(item.id)}
          contentContainerStyle={{ paddingHorizontal: Spacing.three, paddingBottom: insets.bottom + 96 }}
          stickySectionHeadersEnabled={false}
          renderSectionHeader={({ section }) => (
            <Row style={{ justifyContent: 'space-between', marginTop: Spacing.three, marginBottom: Spacing.one }}>
              <Txt variant="label" color="secondary">{formatDayFull(section.title)}</Txt>
              <Txt variant="caption" color="muted">{formatINR(section.total)}</Txt>
            </Row>
          )}
          renderItem={({ item }) => <TxRow tx={item} showDate={false} />}
          ItemSeparatorComponent={Divider}
          ListEmptyComponent={
            <EmptyState icon="search-outline" title="No transactions" body="Try a different filter, or add one with the + button." />
          }
        />
      )}

      <Pressable
        accessibilityLabel="Add transaction"
        onPress={() => router.push({ pathname: '/transaction/[id]', params: { id: 'new' } })}
        style={({ pressed }) => ({
          position: 'absolute',
          right: Spacing.three,
          bottom: insets.bottom + Spacing.three,
          width: 56,
          height: 56,
          borderRadius: 28,
          backgroundColor: t.accent,
          alignItems: 'center',
          justifyContent: 'center',
          opacity: pressed ? 0.8 : 1,
          elevation: 4,
        })}>
        <Ionicons name="add" size={28} color={t.onAccent} />
      </Pressable>
    </View>
  );
}
