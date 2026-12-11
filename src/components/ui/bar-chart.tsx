import { useState } from 'react';
import { Pressable, View } from 'react-native';

import { Spacing } from '@/constants/theme';
import { useTheme } from '@/hooks/use-theme';
import { formatINRCompact } from '@/lib/money';

import { Txt } from './index';

export interface Bar { label: string; value: number; highlight?: boolean }

/** Single-series vertical bar chart built from Views (no native chart dependency). */
export function BarChart({ bars, height = 120, color }: { bars: Bar[]; height?: number; color: string }) {
  const t = useTheme();
  const [active, setActive] = useState<number | null>(bars.length ? bars.length - 1 : null);
  const max = Math.max(1, ...bars.map((b) => b.value));
  const current = active != null ? bars[active] : null;
  return (
    <View style={{ gap: Spacing.two }}>
      <Txt variant="caption" color="secondary">
        {current ? `${current.label}: ${formatINRCompact(current.value)}` : ' '}
      </Txt>
      <View style={{ flexDirection: 'row', alignItems: 'flex-end', gap: 6, height }}>
        {bars.map((b, i) => {
          const h = Math.max(b.value > 0 ? 4 : 0, (b.value / max) * (height - 20));
          const isActive = i === active;
          return (
            <Pressable
              key={b.label + i}
              onPress={() => setActive(i)}
              accessibilityLabel={`${b.label}: ${formatINRCompact(b.value)}`}
              style={{ flex: 1, alignItems: 'center', justifyContent: 'flex-end', height, gap: 4 }}>
              <View
                style={{
                  width: '100%',
                  height: h,
                  borderTopLeftRadius: 4,
                  borderTopRightRadius: 4,
                  backgroundColor: color,
                  opacity: isActive ? 1 : 0.45,
                }}
              />
              <Txt variant="caption" color={isActive ? 'primary' : 'muted'}>{b.label}</Txt>
            </Pressable>
          );
        })}
      </View>
      <View style={{ height: 1, backgroundColor: t.border }} />
    </View>
  );
}

/** Horizontal proportion bars for a category breakdown. */
export function BreakdownBars({ rows }: { rows: { label: string; value: number; color: string; onPress?: () => void }[] }) {
  const t = useTheme();
  const max = Math.max(1, ...rows.map((r) => r.value));
  const total = rows.reduce((a, r) => a + r.value, 0) || 1;
  return (
    <View style={{ gap: Spacing.two }}>
      {rows.map((r) => (
        <Pressable key={r.label} onPress={r.onPress} disabled={!r.onPress} style={{ gap: 4 }}>
          <View style={{ flexDirection: 'row', justifyContent: 'space-between' }}>
            <Txt variant="caption" numberOfLines={1} style={{ flex: 1 }}>{r.label}</Txt>
            <Txt variant="caption" color="secondary">
              {formatINRCompact(r.value)} · {Math.round((r.value / total) * 100)}%
            </Txt>
          </View>
          <View style={{ height: 8, borderRadius: 4, backgroundColor: t.backgroundSelected, overflow: 'hidden' }}>
            <View style={{ width: `${(r.value / max) * 100}%`, height: '100%', backgroundColor: r.color, borderRadius: 4 }} />
          </View>
        </Pressable>
      ))}
    </View>
  );
}
