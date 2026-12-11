# Expo prototype (retired in Phase 3)

The README of the Expo/React Native prototype at the repo root, kept for reference.

---

A personal spend tracker for India. Every purchase, UPI payment, card swipe, EMI, autopay mandate and bank
transaction in one local-first mobile app. No account, no server: data lives in SQLite on the device.

Built with Expo SDK 58, Expo Router, TypeScript and `expo-sqlite`.

## Features

- **Transactions**: add manually, or paste bank SMS / UPI notifications and let the parser detect amount, direction,
  merchant, account digits, date, payment method and reference number. Reference numbers prevent duplicates.
- **Accounts**: banks, credit cards, UPI apps, wallets, cash, loans. Store the last 4 digits and SMS imports are
  matched to the right account automatically.
- **EMI & Autopay**: track loan EMIs (instalments paid / remaining / outstanding), UPI autopay mandates and
  subscriptions. See what is due in the next 14 days, mark a payment as paid in one tap, or let an imported SMS
  count toward the plan.
- **Dashboard**: monthly spend and income, 6-month trend, breakdown by category and payment method, upcoming dues.
- **Categories**: 14 defaults plus your own.

## Run it

```bash
npm install
npx expo start
```

Scan the QR code with Expo Go (Android / iOS), or press `i` / `a` for a simulator.

## Checks

```bash
npx tsc --noEmit
npx eslint src
npm test
```

## Layout

```
src/
  app/              Expo Router screens
    (tabs)/         Home · Transactions · EMI & Autopay · Accounts
    transaction/    add / edit a transaction (modal)
    recurring/      add / edit an EMI, autopay or subscription (modal)
    account/        add / edit an account (modal)
    import.tsx      paste SMS → review → import
  db/               schema + migrations, typed repository functions
  lib/              money (paise), dates, SMS parser, recurring helpers
  components/       UI primitives, charts, pickers
  constants/        theme, validated chart palette, icons
```
