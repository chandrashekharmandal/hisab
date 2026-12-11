import { router } from 'expo-router';
import { useSQLiteContext } from 'expo-sqlite';
import { useState } from 'react';
import { Alert, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';

import { Button, Card, Divider, EmptyState, IconCircle, Input, ListRow, Row, Screen, SectionHeader, Txt, type IconName } from '@/components/ui';
import { ACCOUNT_ICON } from '@/constants/icons';
import { seriesColor } from '@/constants/palette';
import { Spacing } from '@/constants/theme';
import * as repo from '@/db/repo';
import { ACCOUNT_TYPE_LABEL } from '@/db/types';
import { useColorScheme } from '@/hooks/use-color-scheme';
import { bumpData, useLoader } from '@/hooks/use-data-version';
import { monthRange } from '@/lib/dates';
import { formatINR } from '@/lib/money';

export default function AccountsScreen() {
  const db = useSQLiteContext();
  const scheme = useColorScheme() === 'dark' ? 'dark' : 'light';
  const insets = useSafeAreaInsets();
  const [newCat, setNewCat] = useState('');
  const range = monthRange(new Date());

  const { data } = useLoader(async () => {
    const [accounts, categories, spend] = await Promise.all([
      repo.listAccounts(db),
      repo.listCategories(db),
      repo.spendByAccount(db, range.start, range.end),
    ]);
    return { accounts, categories, spend };
  });

  const addCategory = async () => {
    const name = newCat.trim();
    if (!name) return;
    try {
      await repo.addCategory(db, name, 'pricetag', (data?.categories.length ?? 0) % 8);
      setNewCat('');
      bumpData();
    } catch {
      Alert.alert('Could not add', 'A category with that name already exists.');
    }
  };

  return (
    <Screen style={{ paddingTop: insets.top + Spacing.two }}>
      <Txt variant="title">Accounts</Txt>
      <Button title="Add account" icon="add" onPress={() => router.push({ pathname: '/account/[id]', params: { id: 'new' } })} />
      <Card>
        {data?.accounts.length ? (
          data.accounts.map((a, i) => {
            const s = data.spend.find((x) => x.account_id === a.id);
            return (
              <View key={a.id}>
                {i > 0 ? <Divider /> : null}
                <ListRow
                  left={<IconCircle icon={ACCOUNT_ICON[a.type]} color={seriesColor(a.color, scheme)} />}
                  title={a.name}
                  subtitle={[ACCOUNT_TYPE_LABEL[a.type], a.institution, a.last4 ? `••${a.last4}` : null].filter(Boolean).join(' · ')}
                  right={<Txt>{formatINR(s?.total ?? 0)}</Txt>}
                  rightSub="this month"
                  onPress={() => router.push({ pathname: '/account/[id]', params: { id: String(a.id) } })}
                />
              </View>
            );
          })
        ) : (
          <EmptyState
            icon="wallet-outline"
            title="No accounts"
            body="Add your bank accounts, credit cards and UPI apps. Enter the last 4 digits so SMS imports match automatically."
          />
        )}
      </Card>

      <SectionHeader title="Categories" />
      <Card>
        <Row>
          <Input placeholder="New category" value={newCat} onChangeText={setNewCat} style={{ flex: 1 }} onSubmitEditing={addCategory} />
          <Button title="Add" variant="secondary" onPress={addCategory} />
        </Row>
        <Row style={{ flexWrap: 'wrap' }}>
          {data?.categories.map((c) => (
            <Row key={c.id} gap={6} style={{ paddingVertical: 4, paddingRight: 8 }}>
              <IconCircle icon={c.icon as IconName} color={seriesColor(c.color, scheme)} size={24} />
              <Txt variant="caption">{c.name}</Txt>
            </Row>
          ))}
        </Row>
      </Card>
    </Screen>
  );
}
