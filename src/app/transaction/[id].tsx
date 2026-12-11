import { router, useLocalSearchParams } from 'expo-router';
import { useSQLiteContext } from 'expo-sqlite';
import { useEffect, useState } from 'react';
import { Alert } from 'react-native';

import { DateField, isValidISO } from '@/components/date-field';
import { Button, Chips, Field, Input, Loading, Screen, SelectRow, Spacer, Txt, type IconName } from '@/components/ui';
import { PickerSheet } from '@/components/ui/picker-sheet';
import { ACCOUNT_ICON } from '@/constants/icons';
import { seriesColor } from '@/constants/palette';
import * as repo from '@/db/repo';
import type { Account, Category, TxKind, TxMethod } from '@/db/types';
import { METHOD_LABEL } from '@/db/types';
import { useColorScheme } from '@/hooks/use-color-scheme';
import { bumpData } from '@/hooks/use-data-version';
import { todayISO } from '@/lib/dates';
import { fromPaise, toPaise } from '@/lib/money';

export default function TransactionEditor() {
  const { id } = useLocalSearchParams<{ id: string }>();
  const isNew = id === 'new';
  const db = useSQLiteContext();
  const scheme = useColorScheme() === 'dark' ? 'dark' : 'light';

  const [ready, setReady] = useState(false);
  const [accounts, setAccounts] = useState<Account[]>([]);
  const [categories, setCategories] = useState<Category[]>([]);

  const [amount, setAmount] = useState('');
  const [kind, setKind] = useState<TxKind>('debit');
  const [date, setDate] = useState(todayISO());
  const [merchant, setMerchant] = useState('');
  const [note, setNote] = useState('');
  const [accountId, setAccountId] = useState<number | null>(null);
  const [categoryId, setCategoryId] = useState<number | null>(null);
  const [method, setMethod] = useState<TxMethod>('upi');
  const [refNo, setRefNo] = useState('');
  const [rawText, setRawText] = useState<string | null>(null);
  const [picker, setPicker] = useState<'account' | 'category' | null>(null);
  const [saving, setSaving] = useState(false);

  useEffect(() => {
    (async () => {
      const [a, c] = await Promise.all([repo.listAccounts(db), repo.listCategories(db)]);
      setAccounts(a);
      setCategories(c);
      if (!isNew) {
        const tx = await repo.getTransaction(db, Number(id));
        if (tx) {
          setAmount(String(fromPaise(tx.amount_paise)));
          setKind(tx.kind);
          setDate(tx.occurred_at);
          setMerchant(tx.merchant ?? '');
          setNote(tx.note ?? '');
          setAccountId(tx.account_id);
          setCategoryId(tx.category_id);
          setMethod(tx.method);
          setRefNo(tx.ref_no ?? '');
          setRawText(tx.raw_text);
        }
      }
      setReady(true);
    })();
  }, [db, id, isNew]);

  const save = async () => {
    const paise = toPaise(amount);
    if (paise <= 0) return Alert.alert('Amount required', 'Enter an amount greater than zero.');
    if (!isValidISO(date)) return Alert.alert('Invalid date', 'Use the format YYYY-MM-DD.');
    setSaving(true);
    try {
      const input = {
        account_id: accountId,
        category_id: categoryId,
        recurring_id: null,
        amount_paise: paise,
        kind,
        occurred_at: date,
        merchant: merchant.trim() || null,
        note: note.trim() || null,
        method,
        source: 'manual' as const,
        ref_no: refNo.trim() || null,
        raw_text: rawText,
        dedupe_key: null,
      };
      if (isNew) await repo.insertTransaction(db, input);
      else await repo.updateTransaction(db, Number(id), { ...input, source: 'manual' });
      bumpData();
      router.back();
    } finally {
      setSaving(false);
    }
  };

  const remove = () => {
    Alert.alert('Delete transaction?', 'This cannot be undone.', [
      { text: 'Cancel', style: 'cancel' },
      {
        text: 'Delete',
        style: 'destructive',
        onPress: async () => {
          await repo.deleteTransaction(db, Number(id));
          bumpData();
          router.back();
        },
      },
    ]);
  };

  if (!ready) return <Loading />;

  const account = accounts.find((a) => a.id === accountId) ?? null;
  const category = categories.find((c) => c.id === categoryId) ?? null;

  return (
    <Screen>
      <Chips<TxKind>
        value={kind}
        onChange={setKind}
        options={[
          { value: 'debit', label: 'Spent', icon: 'arrow-up' },
          { value: 'credit', label: 'Received', icon: 'arrow-down' },
        ]}
      />
      <Field label="Amount (₹)">
        <Input value={amount} onChangeText={setAmount} keyboardType="decimal-pad" placeholder="0.00" autoFocus={isNew} style={{ fontSize: 28, fontWeight: '700' }} />
      </Field>
      <Field label={kind === 'debit' ? 'Paid to' : 'Received from'}>
        <Input value={merchant} onChangeText={setMerchant} placeholder="Swiggy, Amazon, landlord…" />
      </Field>
      <DateField label="Date" value={date} onChange={setDate} />
      <Field label="Account">
        <SelectRow value={account ? `${account.name}${account.last4 ? ` ••${account.last4}` : ''}` : null} placeholder="Choose account" onPress={() => setPicker('account')} icon={account ? ACCOUNT_ICON[account.type] : 'wallet-outline'} />
      </Field>
      <Field label="Category">
        <SelectRow value={category?.name ?? null} placeholder="Choose category" onPress={() => setPicker('category')} icon={(category?.icon as IconName) ?? 'pricetag-outline'} />
      </Field>
      <Field label="Payment method">
        <Chips<TxMethod>
          value={method}
          onChange={setMethod}
          options={(Object.keys(METHOD_LABEL) as TxMethod[]).map((m) => ({ value: m, label: METHOD_LABEL[m] }))}
        />
      </Field>
      <Field label="Note">
        <Input value={note} onChangeText={setNote} placeholder="Optional" />
      </Field>
      <Field label="Reference / UTR">
        <Input value={refNo} onChangeText={setRefNo} placeholder="Optional" autoCapitalize="characters" />
      </Field>
      {rawText ? (
        <Field label="Original message">
          <Txt variant="mono" color="muted">{rawText}</Txt>
        </Field>
      ) : null}
      <Spacer />
      <Button title={isNew ? 'Add transaction' : 'Save changes'} onPress={save} loading={saving} />
      {!isNew ? <Button title="Delete" variant="ghost" onPress={remove} /> : null}

      <PickerSheet<number | null>
        visible={picker === 'account'}
        title="Account"
        value={accountId}
        onClose={() => setPicker(null)}
        onSelect={setAccountId}
        options={[
          { value: null, label: 'No account', icon: 'remove-circle-outline' },
          ...accounts.map((a) => ({ value: a.id, label: a.name, sublabel: a.last4 ? `••${a.last4}` : undefined, icon: ACCOUNT_ICON[a.type], color: seriesColor(a.color, scheme) })),
        ]}
        footer={<Button title="Add account" variant="secondary" onPress={() => { setPicker(null); router.push({ pathname: '/account/[id]', params: { id: 'new' } }); }} />}
      />
      <PickerSheet<number | null>
        visible={picker === 'category'}
        title="Category"
        value={categoryId}
        onClose={() => setPicker(null)}
        onSelect={setCategoryId}
        options={[
          { value: null, label: 'Uncategorised', icon: 'remove-circle-outline' },
          ...categories.map((c) => ({ value: c.id, label: c.name, icon: c.icon as IconName, color: seriesColor(c.color, scheme) })),
        ]}
      />
    </Screen>
  );
}
