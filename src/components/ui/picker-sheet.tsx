import { Ionicons } from '@expo/vector-icons';
import { FlatList, Modal, Pressable, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';

import { Spacing } from '@/constants/theme';
import { useTheme } from '@/hooks/use-theme';

import { IconButton, Txt, type IconName } from './index';

export interface PickerOption<T> {
  value: T;
  label: string;
  sublabel?: string;
  icon?: IconName;
  color?: string;
}

export function PickerSheet<T extends string | number | null>({
  visible,
  title,
  options,
  value,
  onSelect,
  onClose,
  footer,
}: {
  visible: boolean;
  title: string;
  options: PickerOption<T>[];
  value: T | null;
  onSelect: (v: T) => void;
  onClose: () => void;
  footer?: React.ReactNode;
}) {
  const t = useTheme();
  const insets = useSafeAreaInsets();
  return (
    <Modal visible={visible} animationType="slide" transparent onRequestClose={onClose}>
      <Pressable style={{ flex: 1, backgroundColor: '#00000066' }} onPress={onClose} />
      <View
        style={{
          backgroundColor: t.background,
          borderTopLeftRadius: 20,
          borderTopRightRadius: 20,
          maxHeight: '70%',
          paddingBottom: insets.bottom + Spacing.two,
        }}>
        <View
          style={{
            flexDirection: 'row',
            alignItems: 'center',
            justifyContent: 'space-between',
            padding: Spacing.three,
            paddingBottom: Spacing.two,
          }}>
          <Txt variant="heading">{title}</Txt>
          <IconButton icon="close" onPress={onClose} />
        </View>
        <FlatList
          data={options}
          keyExtractor={(o) => String(o.value)}
          renderItem={({ item }) => {
            const selected = item.value === value;
            return (
              <Pressable
                onPress={() => {
                  onSelect(item.value);
                  onClose();
                }}
                style={({ pressed }) => ({
                  flexDirection: 'row',
                  alignItems: 'center',
                  gap: Spacing.three,
                  paddingHorizontal: Spacing.three,
                  paddingVertical: 12,
                  backgroundColor: pressed ? t.backgroundElement : 'transparent',
                })}>
                {item.icon ? (
                  <Ionicons name={item.icon} size={20} color={item.color ?? t.textSecondary} />
                ) : null}
                <View style={{ flex: 1 }}>
                  <Txt>{item.label}</Txt>
                  {item.sublabel ? <Txt variant="caption" color="secondary">{item.sublabel}</Txt> : null}
                </View>
                {selected ? <Ionicons name="checkmark" size={20} color={t.accent} /> : null}
              </Pressable>
            );
          }}
          ListFooterComponent={footer ? <View style={{ padding: Spacing.three }}>{footer}</View> : undefined}
        />
      </View>
    </Modal>
  );
}
