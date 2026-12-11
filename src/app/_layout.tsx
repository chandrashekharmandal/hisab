import { DarkTheme, DefaultTheme, Stack, ThemeProvider } from 'expo-router';
import { StatusBar } from 'expo-status-bar';
import { SQLiteProvider } from 'expo-sqlite';
import { Suspense } from 'react';
import { useColorScheme } from 'react-native';

import { Loading } from '@/components/ui';
import { Colors } from '@/constants/theme';
import { DB_NAME, migrate } from '@/db';

export default function RootLayout() {
  const scheme = useColorScheme() === 'dark' ? 'dark' : 'light';
  const c = Colors[scheme];
  const navTheme = scheme === 'dark' ? DarkTheme : DefaultTheme;
  return (
    <ThemeProvider
      value={{
        ...navTheme,
        colors: { ...navTheme.colors, background: c.background, card: c.background, text: c.text, primary: c.accent, border: c.border },
      }}>
      <StatusBar style={scheme === 'dark' ? 'light' : 'dark'} />
      <Suspense fallback={<Loading />}>
        <SQLiteProvider databaseName={DB_NAME} onInit={migrate} useSuspense>
          <Stack screenOptions={{ headerTransparent: false, headerStyle: { backgroundColor: c.background }, headerTintColor: c.accent, headerTitleStyle: { color: c.text } }}>
            <Stack.Screen name="(tabs)" options={{ headerShown: false }} />
            <Stack.Screen name="transaction/[id]" options={{ presentation: 'modal', title: 'Transaction' }} />
            <Stack.Screen name="recurring/[id]" options={{ presentation: 'modal', title: 'EMI / Autopay' }} />
            <Stack.Screen name="account/[id]" options={{ presentation: 'modal', title: 'Account' }} />
            <Stack.Screen name="import" options={{ presentation: 'modal', title: 'Import from SMS' }} />
          </Stack>
        </SQLiteProvider>
      </Suspense>
    </ThemeProvider>
  );
}
