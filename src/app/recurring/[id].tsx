import { router, useLocalSearchParams } from 'expo-router';
import { useSQLiteContext } from 'expo-sqlite';
import { useEffect, useState } from 'react';
import { Alert, Switch } from 'react-native';

import { DateField, isValidISO } from '@/components/date-field';
import { Button, Card, Chips, Field, Input, Loading, Row, Screen, SelectRow, Spacer, Txt, type IconName } from '@/components/ui';
import { PickerSheet } from '@/components/ui/picker-sheet';
import { ACCOUNT_ICON } from '@/constants/icons';
import { seriesColor } from '@/constants/palette';
import * as repo from '@/db/repo';
import type { Account, Category, Frequency, RecurringKind } from '@/db/types';
import { FREQUENCY_LABEL, RECURRING_KIND_LABEL } from '@/db/types';
import { useColorScheme } from '@/hooks/use-color-scheme';
import { bumpData } from '@/hooks/use-data-version';
import { todayISO } from '@/lib/dates';
import { formatINR, fromPaise, toPaise } from '@/lib/money';
import { useTheme } from '@/hooks/use-theme';

export default function RecurringEditor() {
  const { id } = useLocalSearchParams<{ id: string }>();
  const isNew = id === 'new';
  const db = useSQLiteContext();
  const t = useTheme();
  const scheme = useColorScheme() === 'dark' ? 'dark' : 'light';

  const [ready, setReady] = useState(false);
  const [accounts, setAccounts] = useState<Account[]>([]);
  const [categories, setCategories] = useState<Category[]>([]);

  const [name, setName] = useState('');
  const [kind, setKind] = useState<RecurringKind>('emi');
  const [amount, setAmount] = useState('');
  const [frequency, setFrequency] = useState<Frequency>('monthly');
  const [startDate, setStartDate] = useState(todayISO());
  const [nextDue, setNextDue] = useState(todayISO());
  const [endDate, setEndDate] = useState('');
  const [total, setTotal] = useState('');
  const [paid, setPaid] = useState('0');
  const [merchant, setMerchant] = useState('');
  const [accountId, setAccountId] = useState<number | null>(null);
  const [categoryId, setCategoryId] = useState<number | null>(null);
  const [active, setActive] = useState(true);
  const [picker, setPicker] = useState<'account' | 'category' | null>(null);
  const [saving, setSaving] = useState(false);

  useEffect(() => {
    (async () => {
      const [a, c] = await Promise.all([repo.listAccounts(db), repo.listCategories(db)]);
      setAccounts(a);
      setCategories(c);
      if (isNew) {
        setCategoryId(c.find((x) => x.name.startsWith('EMI'))?.id ?? null);
      } else {
        const r = await repo.getRecurring(db, Number(id));
        if (r) {
          setName(r.name);
          setKind(r.kind);
          setAmount(String(fromPaise(r.amount_paise)));
          setFrequency(r.frequency);
          setStartDate(r.start_date);
          setNextDue(r.next_due);
          setEndDate(r.end_date ?? '');
          setTotal(r.total_installments != null ? String(r.total_installments) : '');
          setPaid(String(r.paid_installments));
          setMerchant(r.merchant ?? '');
          setAccountId(r.account_id);
          setCategoryId(r.category_id);
          setActive(r.active === 1);
        }
      }
      setReady(true);
    })();
  }, [db, id, isNew]);

  const onKindChange = (k: RecurringKind) => {
    setKind(k);
    const want = k === 'emi' ? 'EMI' : k === 'subscription' ? 'Subscriptions' : 'Bills';
    const c = categories.find((x) => x.name.startsWith(want));
    if (c) setCategoryId(c.id);
  };

  const save = async () => {
    const paise = toPaise(amount);
    if (!name.trim()) return Alert.alert('Name required');
    if (paise <= 0) return Alert.alert('Amount required', 'Enter an amount greater than zero.');
    if (!isValidISO(nextDue) || !isValidISO(startDate)) return Alert.alert('Invalid date', 'Use the format YYYY-MM-DD.');
    if (endDate && !isValidISO(endDate)) return Alert.alert('Invalid end date', 'Use the format YYYY-MM-DD.');
    setSaving(true);
    try {
      const input = {
        name: name.trim(),
        kind,
        account_id: accountId,
        category_id: categoryId,
        amount_paise: paise,
        frequency,
        start_date: startDate,
        next_due: nextDue,
        end_date: endDate || null,
        total_installments: total ? Number(total) : null,
        paid_installments: Number(paid) || 0,
        merchant: merchant.trim() || null,
        active: active ? 1 : 0,
      };
      await repo.upsertRecurring(db, input, isNew ? undefined : Number(id));
      bumpData();
      router.back();
    } finally {
      setSaving(false);
    }
  };

  const remove = () => {
    Alert.alert('Delete?', 'Past payments already recorded stay in your transactions.', [
      { text: 'Cancel', style: 'cancel' },
      {
        text: 'Delete',
        style: 'destructive',
        onPress: async () => {
          await repo.deleteRecurring(db, Number(id));
          bumpData();
          router.back();
        },
      },
    ]);
  };

  if (!ready) return <Loading />;

  const account = accounts.find((a) => a.id === accountId) ?? null;
  const category = categories.find((c) => c.id === categoryId) ?? null;
  const paise = toPaise(amount);
  const totalN = Number(total) || 0;
  const paidN = Number(paid) || 0;

  return (
    <Screen>
      <Chips<RecurringKind>
        value={kind}
        onChange={onKindChange}
        options={(Object.keys(RECURRING_KIND_LABEL) as RecurringKind[]).map((k) => ({ value: k, label: RECURRING_KIND_LABEL[k] }))}
      />
      <Field label="Name">
        <Input value={name} onChangeText={setName} placeholder={kind === 'emi' ? 'Car loan EMI' : kind === 'subscription' ? 'Netflix' : 'Electricity autopay'} />
      </Field>
      <Field label="Amount per payment (₹)">
        <Input value={amount} onChangeText={setAmount} keyboardType="decimal-pad" placeholder="0.00" style={{ fontSize: 24, fontWeight: '700' }} />
      </Field>
      <Field label="Frequency">
        <Chips<Frequency>
          value={frequency}
          onChange={setFrequency}
          options={(Object.keys(FREQUENCY_LABEL) as Frequency[]).map((f) => ({ value: f, label: FREQUENCY_LABEL[f] }))}
        />
      </Field>
      <DateField label="Next due" value={nextDue} onChange={setNextDue} />
      <Field label="Started on">
        <Input value={startDate} onChangeText={setStartDate} placeholder="YYYY-MM-DD" />
      </Field>
      {kind === 'emi' ? (
        <>
          <Row>
            <Field label="Total instalments">
              <Input value={total} onChangeText={setTotal} keyboardType="number-pad" placeholder="e.g. 36" style={{ width: 150 }} />
            </Field>
            <Field label="Already paid">
              <Input value={paid} onChangeText={setPaid} keyboardType="number-pad" style={{ width: 150 }} />
            </Field>
          </Row>
          {totalN > 0 && paise > 0 ? (
            <Card>
              <Txt variant="caption" color="secondary">
                {Math.max(0, totalN - paidN)} of {totalN} instalments left · {formatINR(Math.max(0, totalN - paidN) * paise)} outstanding
              </Txt>
            </Card>
          ) : null}
        </>
      ) : (
        <Field label="Ends on (optional)">
          <Input value={endDate} onChangeText={setEndDate} placeholder="YYYY-MM-DD" />
        </Field>
      )}
      <Field label="Account">
        <SelectRow value={account ? account.name : null} placeholder="Paid from" onPress={() => setPicker('account')} icon={account ? ACCOUNT_ICON[account.type] : 'wallet-outline'} />
      </Field>
      <Field label="Category">
        <SelectRow value={category?.name ?? null} placeholder="Choose category" onPress={() => setPicker('category')} icon={(category?.icon as IconName) ?? 'pricetag-outline'} />
      </Field>
      <Field label="Merchant name in SMS" hint="Used to match imported SMS alerts to this plan.">
        <Input value={merchant} onChangeText={setMerchant} placeholder="e.g. NETFLIX, BAJAJ FIN" autoCapitalize="characters" />
      </Field>
      {!isNew ? (
        <Row style={{ justifyContent: 'space-between' }}>
          <Txt>Active</Txt>
          <Switch value={active} onValueChange={setActive} trackColor={{ true: t.accent }} />
        </Row>
      ) : null}
      <Spacer />
      <Button title={isNew ? 'Add' : 'Save changes'} onPress={save} loading={saving} />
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
