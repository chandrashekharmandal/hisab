import { Ionicons } from '@expo/vector-icons';
import type { ComponentProps, ReactNode } from 'react';
import {
  ActivityIndicator,
  Pressable,
  ScrollView,
  StyleSheet,
  Text,
  TextInput,
  View,
  type PressableProps,
  type StyleProp,
  type TextInputProps,
  type ViewStyle,
} from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';

import { Fonts, Spacing } from '@/constants/theme';
import { useTheme } from '@/hooks/use-theme';

export type IconName = ComponentProps<typeof Ionicons>['name'];

// ---------- Layout ----------

export function Screen({
  children,
  scroll = true,
  padded = true,
  style,
  bottomInset = true,
}: {
  children: ReactNode;
  scroll?: boolean;
  padded?: boolean;
  style?: StyleProp<ViewStyle>;
  bottomInset?: boolean;
}) {
  const t = useTheme();
  const insets = useSafeAreaInsets();
  const padding = padded ? Spacing.three : 0;
  if (!scroll) {
    return (
      <View style={[{ flex: 1, backgroundColor: t.background, padding }, style]}>{children}</View>
    );
  }
  return (
    <ScrollView
      style={{ flex: 1, backgroundColor: t.background }}
      contentContainerStyle={[
        { padding, paddingBottom: (bottomInset ? insets.bottom : 0) + Spacing.six, gap: Spacing.three },
        style,
      ]}
      keyboardShouldPersistTaps="handled"
      contentInsetAdjustmentBehavior="automatic"
      automaticallyAdjustKeyboardInsets>
      {children}
    </ScrollView>
  );
}

export function Card({ children, style }: { children: ReactNode; style?: StyleProp<ViewStyle> }) {
  const t = useTheme();
  return (
    <View
      style={[
        { backgroundColor: t.backgroundElement, borderRadius: 16, padding: Spacing.three, gap: Spacing.two },
        style,
      ]}>
      {children}
    </View>
  );
}

export function Row({ children, style, gap = Spacing.two }: { children: ReactNode; style?: StyleProp<ViewStyle>; gap?: number }) {
  return <View style={[{ flexDirection: 'row', alignItems: 'center', gap }, style]}>{children}</View>;
}

export function Spacer({ h = Spacing.three }: { h?: number }) {
  return <View style={{ height: h }} />;
}

export function Divider() {
  const t = useTheme();
  return <View style={{ height: StyleSheet.hairlineWidth, backgroundColor: t.border, marginVertical: Spacing.one }} />;
}

// ---------- Text ----------

type TxtVariant = 'title' | 'heading' | 'body' | 'label' | 'caption' | 'mono';

export function Txt({
  children,
  variant = 'body',
  color,
  style,
  numberOfLines,
  align,
}: {
  children: ReactNode;
  variant?: TxtVariant;
  color?: 'primary' | 'secondary' | 'muted' | 'accent' | 'danger' | 'success' | 'warning' | 'onAccent';
  style?: StyleProp<ViewStyle>;
  numberOfLines?: number;
  align?: 'left' | 'center' | 'right';
}) {
  const t = useTheme();
  const colorMap = {
    primary: t.text,
    secondary: t.textSecondary,
    muted: t.textMuted,
    accent: t.accent,
    danger: t.danger,
    success: t.success,
    warning: t.warning,
    onAccent: t.onAccent,
  } as const;
  return (
    <Text
      numberOfLines={numberOfLines}
      style={[txt[variant], { color: colorMap[color ?? 'primary'], textAlign: align }, style as object]}>
      {children}
    </Text>
  );
}

const txt = StyleSheet.create({
  title: { fontSize: 28, lineHeight: 34, fontWeight: '700', letterSpacing: -0.4 },
  heading: { fontSize: 18, lineHeight: 24, fontWeight: '600' },
  body: { fontSize: 16, lineHeight: 22, fontWeight: '500' },
  label: { fontSize: 13, lineHeight: 18, fontWeight: '600', textTransform: 'uppercase', letterSpacing: 0.6 },
  caption: { fontSize: 13, lineHeight: 18, fontWeight: '500' },
  mono: { fontSize: 13, lineHeight: 18, fontFamily: Fonts.mono },
});

export function SectionHeader({ title, action, onAction }: { title: string; action?: string; onAction?: () => void }) {
  return (
    <Row style={{ justifyContent: 'space-between', marginTop: Spacing.two }}>
      <Txt variant="label" color="secondary">{title}</Txt>
      {action && onAction ? (
        <Pressable onPress={onAction} hitSlop={8}>
          <Txt variant="caption" color="accent">{action}</Txt>
        </Pressable>
      ) : null}
    </Row>
  );
}

// ---------- Buttons ----------

export function Button({
  title,
  onPress,
  variant = 'primary',
  icon,
  loading,
  disabled,
  style,
  ...rest
}: {
  title: string;
  onPress?: () => void;
  variant?: 'primary' | 'secondary' | 'ghost' | 'danger';
  icon?: IconName;
  loading?: boolean;
  disabled?: boolean;
  style?: StyleProp<ViewStyle>;
} & Omit<PressableProps, 'style' | 'onPress' | 'disabled'>) {
  const t = useTheme();
  const bg = {
    primary: t.accent,
    secondary: t.backgroundSelected,
    ghost: 'transparent',
    danger: t.danger,
  }[variant];
  const fg = variant === 'primary' || variant === 'danger' ? t.onAccent : variant === 'ghost' ? t.accent : t.text;
  const isDisabled = disabled || loading;
  return (
    <Pressable
      accessibilityRole="button"
      onPress={onPress}
      disabled={isDisabled}
      style={({ pressed }) => [
        {
          backgroundColor: bg,
          opacity: isDisabled ? 0.5 : pressed ? 0.8 : 1,
          paddingVertical: 12,
          paddingHorizontal: Spacing.three,
          borderRadius: 12,
          flexDirection: 'row',
          alignItems: 'center',
          justifyContent: 'center',
          gap: Spacing.two,
        },
        style,
      ]}
      {...rest}>
      {loading ? <ActivityIndicator color={fg} /> : icon ? <Ionicons name={icon} size={18} color={fg} /> : null}
      <Text style={{ color: fg, fontSize: 16, fontWeight: '600' }}>{title}</Text>
    </Pressable>
  );
}

export function IconButton({ icon, onPress, color, size = 22 }: { icon: IconName; onPress?: () => void; color?: string; size?: number }) {
  const t = useTheme();
  return (
    <Pressable onPress={onPress} hitSlop={10} style={({ pressed }) => ({ opacity: pressed ? 0.6 : 1, padding: Spacing.one })}>
      <Ionicons name={icon} size={size} color={color ?? t.text} />
    </Pressable>
  );
}

// ---------- Forms ----------

export function Field({
  label,
  hint,
  children,
}: {
  label: string;
  hint?: string;
  children: ReactNode;
}) {
  return (
    <View style={{ gap: Spacing.one }}>
      <Txt variant="caption" color="secondary">{label}</Txt>
      {children}
      {hint ? <Txt variant="caption" color="muted">{hint}</Txt> : null}
    </View>
  );
}

export function Input(props: TextInputProps) {
  const t = useTheme();
  return (
    <TextInput
      placeholderTextColor={t.textMuted}
      {...props}
      style={[
        {
          backgroundColor: t.backgroundElement,
          color: t.text,
          borderRadius: 12,
          paddingHorizontal: Spacing.three,
          paddingVertical: 12,
          fontSize: 16,
          borderWidth: 1,
          borderColor: t.border,
        },
        props.multiline ? { minHeight: 120, textAlignVertical: 'top' } : null,
        props.style,
      ]}
    />
  );
}

/** Horizontal chip selector for small enums. */
export function Chips<T extends string>({
  options,
  value,
  onChange,
}: {
  options: { value: T; label: string; icon?: IconName }[];
  value: T | null;
  onChange: (v: T) => void;
}) {
  const t = useTheme();
  return (
    <ScrollView horizontal showsHorizontalScrollIndicator={false} contentContainerStyle={{ gap: Spacing.two }}>
      {options.map((o) => {
        const selected = o.value === value;
        return (
          <Pressable
            key={o.value}
            onPress={() => onChange(o.value)}
            accessibilityRole="button"
            accessibilityState={{ selected }}
            style={{
              flexDirection: 'row',
              alignItems: 'center',
              gap: 6,
              paddingVertical: 8,
              paddingHorizontal: 14,
              borderRadius: 999,
              backgroundColor: selected ? t.accent : t.backgroundElement,
              borderWidth: 1,
              borderColor: selected ? t.accent : t.border,
            }}>
            {o.icon ? <Ionicons name={o.icon} size={14} color={selected ? t.onAccent : t.textSecondary} /> : null}
            <Text style={{ color: selected ? t.onAccent : t.text, fontWeight: '600', fontSize: 14 }}>{o.label}</Text>
          </Pressable>
        );
      })}
    </ScrollView>
  );
}

/** A row that looks like a select input and opens a picker when pressed. */
export function SelectRow({ label, value, placeholder = 'Choose', onPress, icon }: { label?: string; value: string | null; placeholder?: string; onPress: () => void; icon?: IconName }) {
  const t = useTheme();
  return (
    <Pressable
      onPress={onPress}
      accessibilityRole="button"
      style={({ pressed }) => ({
        backgroundColor: t.backgroundElement,
        borderRadius: 12,
        paddingHorizontal: Spacing.three,
        paddingVertical: 12,
        borderWidth: 1,
        borderColor: t.border,
        flexDirection: 'row',
        alignItems: 'center',
        gap: Spacing.two,
        opacity: pressed ? 0.7 : 1,
      })}>
      {icon ? <Ionicons name={icon} size={18} color={t.textSecondary} /> : null}
      <Text style={{ flex: 1, fontSize: 16, color: value ? t.text : t.textMuted }} numberOfLines={1}>
        {value ?? placeholder}
      </Text>
      {label ? <Text style={{ color: t.textMuted, fontSize: 13 }}>{label}</Text> : null}
      <Ionicons name="chevron-down" size={16} color={t.textMuted} />
    </Pressable>
  );
}

// ---------- Display ----------

export function IconCircle({ icon, color, size = 40 }: { icon: IconName; color: string; size?: number }) {
  return (
    <View
      style={{
        width: size,
        height: size,
        borderRadius: size / 2,
        backgroundColor: color + '22',
        alignItems: 'center',
        justifyContent: 'center',
      }}>
      <Ionicons name={icon} size={size * 0.5} color={color} />
    </View>
  );
}

export function Pill({ text, tone = 'neutral' }: { text: string; tone?: 'neutral' | 'danger' | 'success' | 'warning' | 'accent' }) {
  const t = useTheme();
  const color = { neutral: t.textSecondary, danger: t.danger, success: t.success, warning: t.warning, accent: t.accent }[tone];
  return (
    <View style={{ paddingHorizontal: 8, paddingVertical: 2, borderRadius: 999, backgroundColor: color + '1f' }}>
      <Text style={{ color, fontSize: 12, fontWeight: '600' }}>{text}</Text>
    </View>
  );
}

export function EmptyState({ icon, title, body, action }: { icon: IconName; title: string; body?: string; action?: ReactNode }) {
  const t = useTheme();
  return (
    <View style={{ alignItems: 'center', gap: Spacing.two, paddingVertical: Spacing.five }}>
      <Ionicons name={icon} size={40} color={t.textMuted} />
      <Txt variant="heading" align="center">{title}</Txt>
      {body ? <Txt color="secondary" align="center" style={{ maxWidth: 280 }}>{body}</Txt> : null}
      {action}
    </View>
  );
}

export function Loading() {
  const t = useTheme();
  return (
    <View style={{ flex: 1, alignItems: 'center', justifyContent: 'center', padding: Spacing.five }}>
      <ActivityIndicator color={t.accent} />
    </View>
  );
}

export function StatTile({ label, value, sub, tone }: { label: string; value: string; sub?: string; tone?: 'danger' | 'success' | 'primary' }) {
  return (
    <Card style={{ flex: 1, gap: 2 }}>
      <Txt variant="caption" color="secondary">{label}</Txt>
      <Txt variant="heading" color={tone === 'danger' ? 'danger' : tone === 'success' ? 'success' : 'primary'} numberOfLines={1}>
        {value}
      </Txt>
      {sub ? <Txt variant="caption" color="muted">{sub}</Txt> : null}
    </Card>
  );
}

export function ListRow({
  left,
  title,
  subtitle,
  right,
  rightSub,
  onPress,
}: {
  left?: ReactNode;
  title: string;
  subtitle?: string;
  right?: ReactNode;
  rightSub?: string;
  onPress?: () => void;
}) {
  const t = useTheme();
  return (
    <Pressable
      onPress={onPress}
      disabled={!onPress}
      style={({ pressed }) => ({
        flexDirection: 'row',
        alignItems: 'center',
        gap: Spacing.three,
        paddingVertical: 10,
        opacity: pressed ? 0.6 : 1,
      })}>
      {left}
      <View style={{ flex: 1, gap: 1 }}>
        <Txt numberOfLines={1}>{title}</Txt>
        {subtitle ? <Txt variant="caption" color="secondary" numberOfLines={1}>{subtitle}</Txt> : null}
      </View>
      <View style={{ alignItems: 'flex-end', gap: 1 }}>
        {right}
        {rightSub ? <Text style={{ color: t.textMuted, fontSize: 12 }}>{rightSub}</Text> : null}
      </View>
    </Pressable>
  );
}
