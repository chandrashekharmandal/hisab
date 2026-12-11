import { router, useLocalSearchParams } from 'expo-router';
import { useSQLiteContext } from 'expo-sqlite';
import { useEffect, useState } from 'react';
import { Alert, Pressable, View } from 'react-native';

import { Button, Chips, Field, Input, Loading, Row, Screen, Spacer } from '@/components/ui';
import { ACCOUNT_ICON } from '@/constants/icons';
import { Series } from '@/constants/palette';
import * as repo from '@/db/repo';
import { ACCOUNT_TYPE_LABEL, type AccountType } from '@/db/types';
import { useColorScheme } from '@/hooks/use-color-scheme';
import { bumpData } from '@/hooks/use-data-version';

export default function AccountEditor() {
  const { id, last4: last4Param, institution: instParam } = useLocalSearchParams<{ id: string; last4?: string; institution?: string }>();
  const isNew = id === 'new';
  const db = useSQLiteContext();
  const scheme = useColorScheme() === 'dark' ? 'dark' : 'light';

  const [ready, setReady] = useState(isNew);
  const [name, setName] = useState(instParam ? `${instParam}${last4Param ? ` ••${last4Param}` : ''}` : '');
  const [type, setType] = useState<AccountType>('bank');
  const [institution, setInstitution] = useState(instParam ?? '');
  const [last4, setLast4] = useState(last4Param ?? '');
  const [color, setColor] = useState(0);
  const [saving, setSaving] = useState(false);

  useEffect(() => {
    if (isNew) return;
    (async () => {
      const a = await repo.getAccount(db, Number(id));
      if (a) {
        setName(a.name);
        setType(a.type);
        setInstitution(a.institution ?? '');
        setLast4(a.last4 ?? '');
        setColor(a.color);
      }
      setReady(true);
    })();
  }, [db, id, isNew]);

  const save = async () => {
    if (!name.trim()) return Alert.alert('Name required');
    setSaving(true);
    try {
      await repo.upsertAccount(
        db,
        { name: name.trim(), type, institution: institution.trim() || null, last4: last4.trim() || null, color },
        isNew ? undefined : Number(id),
      );
      bumpData();
      router.back();
    } finally {
      setSaving(false);
    }
  };

  const remove = () => {
    Alert.alert('Delete account?', 'Transactions stay but lose their account link.', [
      { text: 'Cancel', style: 'cancel' },
      {
        text: 'Delete',
        style: 'destructive',
        onPress: async () => {
          await repo.deleteAccount(db, Number(id));
          bumpData();
          router.back();
        },
      },
    ]);
  };

  if (!ready) return <Loading />;

  return (
    <Screen>
      <Field label="Type">
        <Chips<AccountType>
          value={type}
          onChange={setType}
          options={(Object.keys(ACCOUNT_TYPE_LABEL) as AccountType[]).map((k) => ({ value: k, label: ACCOUNT_TYPE_LABEL[k], icon: ACCOUNT_ICON[k] }))}
        />
      </Field>
      <Field label="Name">
        <Input value={name} onChangeText={setName} placeholder="HDFC Savings, Amazon ICICI card, PhonePe…" />
      </Field>
      <Field label="Bank / provider">
        <Input value={institution} onChangeText={setInstitution} placeholder="HDFC Bank" />
      </Field>
      <Field label="Last 4 digits" hint="Matches SMS alerts like “A/c XX1234” to this account.">
        <Input value={last4} onChangeText={(v) => setLast4(v.replace(/\D/g, '').slice(0, 4))} keyboardType="number-pad" placeholder="1234" maxLength={4} />
      </Field>
      <Field label="Colour">
        <Row>
          {Series[scheme].map((hex, i) => (
            <Pressable key={hex} onPress={() => setColor(i)} accessibilityLabel={`Colour ${i + 1}`}>
              <View style={{ width: 32, height: 32, borderRadius: 16, backgroundColor: hex, borderWidth: color === i ? 3 : 0, borderColor: '#ffffff', opacity: color === i ? 1 : 0.7 }} />
            </Pressable>
          ))}
        </Row>
      </Field>
      <Spacer />
      <Button title={isNew ? 'Add account' : 'Save changes'} onPress={save} loading={saving} />
      {!isNew ? <Button title="Delete" variant="ghost" onPress={remove} /> : null}
    </Screen>
  );
}
