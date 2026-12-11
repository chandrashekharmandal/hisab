import { isValid, subDays } from 'date-fns';
import { Pressable, View } from 'react-native';

import { Field, Input, Row, Txt } from '@/components/ui';
import { useTheme } from '@/hooks/use-theme';
import { todayISO, toISO, formatDayFull, fromISO } from '@/lib/dates';

/** ISO date text field with quick picks. Keeps the app dependency-free of native pickers. */
export function DateField({ label, value, onChange }: { label: string; value: string; onChange: (v: string) => void }) {
  const t = useTheme();
  const valid = /^\d{4}-\d{2}-\d{2}$/.test(value) && isValid(fromISO(value));
  const quick = [
    { label: 'Today', v: todayISO() },
    { label: 'Yesterday', v: toISO(subDays(new Date(), 1)) },
  ];
  return (
    <Field label={label} hint={valid ? formatDayFull(value) : 'Format: YYYY-MM-DD'}>
      <Row>
        <Input value={value} onChangeText={onChange} placeholder="YYYY-MM-DD" keyboardType="numbers-and-punctuation" style={{ flex: 1, borderColor: valid ? t.border : t.danger }} />
        {quick.map((q) => (
          <Pressable key={q.label} onPress={() => onChange(q.v)} style={{ paddingVertical: 10, paddingHorizontal: 12, borderRadius: 10, backgroundColor: value === q.v ? t.accent : t.backgroundElement }}>
            <Txt variant="caption" color={value === q.v ? 'onAccent' : 'primary'}>{q.label}</Txt>
          </Pressable>
        ))}
      </Row>
      <View />
    </Field>
  );
}

export function isValidISO(value: string): boolean {
  return /^\d{4}-\d{2}-\d{2}$/.test(value) && isValid(fromISO(value));
}
