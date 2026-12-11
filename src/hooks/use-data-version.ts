import { useCallback, useEffect, useState } from 'react';
import { useFocusEffect } from 'expo-router';

type Listener = () => void;
const listeners = new Set<Listener>();
let version = 0;

/** Call after any write so every mounted screen reloads its data. */
export function bumpData(): void {
  version += 1;
  listeners.forEach((l) => l());
}

export function useDataVersion(): number {
  const [v, setV] = useState(version);
  useEffect(() => {
    const l = () => setV(version);
    listeners.add(l);
    return () => {
      listeners.delete(l);
    };
  }, []);
  return v;
}

/**
 * Runs `load` when the screen gains focus and whenever data changes elsewhere.
 * Returns a `loading` flag for first paint and a manual `reload`.
 */
export function useLoader<T>(load: () => Promise<T>, deps: unknown[] = []): { data: T | null; loading: boolean; reload: () => void } {
  const v = useDataVersion();
  const [data, setData] = useState<T | null>(null);
  const [loading, setLoading] = useState(true);
  const [tick, setTick] = useState(0);
  const depsKey = JSON.stringify(deps);

  const run = useCallback(() => {
    let cancelled = false;
    load()
      .then((d) => {
        if (!cancelled) setData(d);
      })
      .catch((e: unknown) => console.warn('load failed', e))
      .finally(() => {
        if (!cancelled) setLoading(false);
      });
    return () => {
      cancelled = true;
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [v, tick, depsKey]);

  useFocusEffect(run);

  return { data, loading, reload: () => setTick((t) => t + 1) };
}
