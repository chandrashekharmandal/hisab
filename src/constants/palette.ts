/** Validated categorical palette (light/dark steps). Fixed order, never cycled. */
export const Series = {
  light: ['#2a78d6', '#eb6834', '#1baf7a', '#eda100', '#e87ba4', '#008300', '#6250d6', '#e34948'],
  dark: ['#3987e5', '#d95926', '#199e70', '#c98500', '#d55181', '#008300', '#9085e9', '#e66767'],
} as const;

export const Status = {
  light: { good: '#008300', warning: '#c98500', critical: '#d63a3a', info: '#2a78d6' },
  dark: { good: '#2fb52f', warning: '#e0a200', critical: '#e66767', info: '#3987e5' },
} as const;

export function seriesColor(index: number, scheme: 'light' | 'dark'): string {
  const list = Series[scheme];
  return list[index % list.length];
}
