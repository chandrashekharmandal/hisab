import { Ionicons } from '@expo/vector-icons';
import * as Clipboard from 'expo-clipboard';
import { router } from 'expo-router';
import { useSQLiteContext } from 'expo-sqlite';
import { useEffect, useState } from 'react';
import { Alert, Pressable, View } from 'react-native';

import { Button, Card, Divider, Input, Pill, Row, Screen, Txt, type IconName } from '@/components/ui';
import { PickerSheet } from '@/components/ui/picker-sheet';
import { ACCOUNT_ICON } from '@/constants/icons';
import { seriesColor } from '@/constants/palette';
import { Spacing } from '@/constants/theme';
import * as repo from '@/db/repo';
import type { Account, Category } from '@/db/types';
import { METHOD_LABEL } from '@/db/types';
import { useColorScheme } from '@/hooks/use-color-scheme';
import { bumpData } from '@/hooks/use-data-version';
import { useTheme } from '@/hooks/use-theme';
import { formatDay } from '@/lib/dates';
import { formatINR } from '@/lib/money';
import { guessCategory, parseMany, type ParsedMessage } from '@/lib/smsParser';

interface Draft {
  parsed: ParsedMessage;
  include: boolean;
  accountId: number | null;
  categoryId: number | null;
  recurringId: number | null;
}

const EXAMPLE = `Rs.1200.00 debited from a/c **1234 on 08-11-26 to VPA swiggy@axisbank (UPI Ref No 629812345678)

Rs 199.00 has been debited from your account XX1234 for NETFLIX via UPI-Autopay on 07-11-26. Ref 112233445566`;

export default function ImportScreen() {
  const db = useSQLiteContext();
  const t = useTheme();
  const scheme = useColorScheme() === 'dark' ? 'dark' : 'light';
  const [text, setText] = useState('');
  const [drafts, setDrafts] = useState<Draft[] | null>(null);
  const [accounts, setAccounts] = useState<Account[]>([]);
  const [categories, setCategories] = useState<Category[]>([]);
  const [recurring, setRecurring] = useState<repo.RecurringRow[]>([]);
  const [picker, setPicker] = useState<{ index: number; what: 'account' | 'category' } | null>(null);
  const [importing, setImporting] = useState(false);

  useEffect(() => {
    (async () => {
      const [a, c, r] = await Promise.all([repo.listAccounts(db), repo.listCategories(db), repo.listRecurring(db, true)]);
      setAccounts(a);
      setCategories(c);
      setRecurring(r);
    })();
  }, [db]);

  const pasteFromClipboard = async () => {
    const s = await Clipboard.getStringAsync();
    if (!s) return Alert.alert('Clipboard is empty', 'Copy a bank SMS or notification first.');
    setText((prev) => (prev ? `${prev}\n\n${s}` : s));
  };

  const parse = async () => {
    const parsed = parseMany(text);
    if (!parsed.length) return Alert.alert('Nothing found', 'No amounts were detected in the pasted text.');
    const out: Draft[] = [];
    for (const p of parsed) {
      const acc = p.last4 ? await repo.findAccountByLast4(db, p.last4) : null;
      const rec = recurring.find(
        (r) =>
          r.amount_paise === p.amountPaise &&
          ((r.merchant && p.merchant && p.merchant.toLowerCase().includes(r.merchant.toLowerCase())) ||
            (p.merchant && r.name.toLowerCase().includes(p.merchant.toLowerCase()))),
      );
      out.push({
        parsed: p,
        include: true,
        accountId: acc?.id ?? null,
        categoryId: rec?.category_id ?? guessCategory(p, categories),
        recurringId: rec?.id ?? null,
      });
    }
    setDrafts(out);
  };

  const update = (i: number, patch: Partial<Draft>) =>
    setDrafts((d) => (d ? d.map((x, j) => (j === i ? { ...x, ...patch } : x)) : d));

  const doImport = async () => {
    if (!drafts) return;
    setImporting(true);
    let added = 0;
    let skipped = 0;
    try {
      for (const d of drafts) {
        if (!d.include) continue;
        const p = d.parsed;
        const id = await repo.insertTransactionIfNew(db, {
          account_id: d.accountId,
          category_id: d.categoryId,
          recurring_id: null,
          amount_paise: p.amountPaise,
          kind: p.kind,
          occurred_at: p.date,
          merchant: p.merchant,
          note: p.bank ? `${p.bank} alert` : null,
          method: p.method,
          source: 'sms',
          ref_no: p.refNo,
          raw_text: p.raw,
          dedupe_key: p.dedupeKey,
        });
        if (id == null) {
          skipped += 1;
          continue;
        }
        added += 1;
        if (d.recurringId) await repo.attachTransactionToRecurring(db, id, d.recurringId);
      }
      bumpData();
      Alert.alert('Imported', `${added} added${skipped ? `, ${skipped} skipped as duplicates` : ''}.`, [
        { text: 'OK', onPress: () => router.back() },
      ]);
    } finally {
      setImporting(false);
    }
  };

  if (!drafts) {
    return (
      <Screen>
        <Txt color="secondary">
          Paste one or more bank SMS alerts or UPI app notifications. Separate messages with a blank line. Amount, date, account digits, merchant and reference number are detected automatically.
        </Txt>
        <Row>
          <Button title="Paste from clipboard" icon="clipboard-outline" variant="secondary" onPress={pasteFromClipboard} style={{ flex: 1 }} />
          <Button title="Example" variant="ghost" onPress={() => setText(EXAMPLE)} />
        </Row>
        <Input multiline value={text} onChangeText={setText} placeholder="Rs.500.00 debited from a/c XX1234 on 08-11-26 to VPA …" style={{ minHeight: 200 }} />
        <Button title="Detect transactions" icon="sparkles-outline" onPress={parse} disabled={!text.trim()} />
        <Card>
          <Txt variant="caption" color="muted">
            Tip: on Android, open your SMS app, long-press the bank thread, select the alerts, copy, and paste here. Reference numbers prevent duplicates if you import the same message twice.
          </Txt>
        </Card>
      </Screen>
    );
  }

  const includeCount = drafts.filter((d) => d.include).length;

  return (
    <Screen>
      <Row style={{ justifyContent: 'space-between' }}>
        <Txt variant="heading">{drafts.length} detected</Txt>
        <Pressable onPress={() => setDrafts(null)}>
          <Txt variant="caption" color="accent">Edit text</Txt>
        </Pressable>
      </Row>
      {drafts.map((d, i) => {
        const p = d.parsed;
        const acc = accounts.find((a) => a.id === d.accountId);
        const cat = categories.find((c) => c.id === d.categoryId);
        const rec = recurring.find((r) => r.id === d.recurringId);
        return (
          <Card key={p.dedupeKey} style={{ opacity: d.include ? 1 : 0.5 }}>
            <Row style={{ justifyContent: 'space-between' }}>
              <Pressable onPress={() => update(i, { include: !d.include })} hitSlop={8} style={{ flexDirection: 'row', alignItems: 'center', gap: 8, flex: 1 }}>
                <Ionicons name={d.include ? 'checkbox' : 'square-outline'} size={22} color={t.accent} />
                <Txt variant="heading" color={p.kind === 'credit' ? 'success' : 'primary'}>
                  {p.kind === 'credit' ? '+' : '−'}{formatINR(p.amountPaise)}
                </Txt>
              </Pressable>
              <Pill text={p.confidence} tone={p.confidence === 'high' ? 'success' : p.confidence === 'medium' ? 'warning' : 'danger'} />
            </Row>
            <Txt numberOfLines={1}>{p.merchant ?? 'Unknown merchant'}</Txt>
            <Txt variant="caption" color="secondary">
              {formatDay(p.date)} · {METHOD_LABEL[p.method]}{p.bank ? ` · ${p.bank}` : ''}{p.last4 ? ` · ••${p.last4}` : ''}{p.refNo ? ` · ref ${p.refNo}` : ''}
            </Txt>
            {rec ? <Pill text={`Counts toward ${rec.name}`} tone="accent" /> : null}
            <Divider />
            <Row>
              <Pressable onPress={() => setPicker({ index: i, what: 'account' })} style={{ flex: 1, flexDirection: 'row', alignItems: 'center', gap: 6 }}>
                <Ionicons name={acc ? ACCOUNT_ICON[acc.type] : 'wallet-outline'} size={16} color={acc ? seriesColor(acc.color, scheme) : t.textMuted} />
                <Txt variant="caption" color={acc ? 'primary' : 'muted'} numberOfLines={1}>{acc?.name ?? 'Choose account'}</Txt>
              </Pressable>
              <Pressable onPress={() => setPicker({ index: i, what: 'category' })} style={{ flex: 1, flexDirection: 'row', alignItems: 'center', gap: 6 }}>
                <Ionicons name={(cat?.icon as IconName) ?? 'pricetag-outline'} size={16} color={cat ? seriesColor(cat.color, scheme) : t.textMuted} />
                <Txt variant="caption" color={cat ? 'primary' : 'muted'} numberOfLines={1}>{cat?.name ?? 'Choose category'}</Txt>
              </Pressable>
            </Row>
            {!acc && p.last4 ? (
              <Pressable
                onPress={() => router.push({ pathname: '/account/[id]', params: { id: 'new', last4: p.last4 ?? '', institution: p.bank ?? '' } })}
                style={{ paddingTop: Spacing.one }}>
                <Txt variant="caption" color="accent">Create account for ••{p.last4}{p.bank ? ` (${p.bank})` : ''}</Txt>
              </Pressable>
            ) : null}
          </Card>
        );
      })}
      <View style={{ height: Spacing.two }} />
      <Button title={`Import ${includeCount} transaction${includeCount === 1 ? '' : 's'}`} onPress={doImport} loading={importing} disabled={includeCount === 0} />

      <PickerSheet<number | null>
        visible={picker?.what === 'account'}
        title="Account"
        value={picker ? drafts[picker.index].accountId : null}
        onClose={() => setPicker(null)}
        onSelect={(v) => picker && update(picker.index, { accountId: v })}
        options={[
          { value: null, label: 'No account', icon: 'remove-circle-outline' },
          ...accounts.map((a) => ({ value: a.id, label: a.name, sublabel: a.last4 ? `••${a.last4}` : undefined, icon: ACCOUNT_ICON[a.type], color: seriesColor(a.color, scheme) })),
        ]}
      />
      <PickerSheet<number | null>
        visible={picker?.what === 'category'}
        title="Category"
        value={picker ? drafts[picker.index].categoryId : null}
        onClose={() => setPicker(null)}
        onSelect={(v) => picker && update(picker.index, { categoryId: v })}
        options={[
          { value: null, label: 'Uncategorised', icon: 'remove-circle-outline' },
          ...categories.map((c) => ({ value: c.id, label: c.name, icon: c.icon as IconName, color: seriesColor(c.color, scheme) })),
        ]}
      />
    </Screen>
  );
}
