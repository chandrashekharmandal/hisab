# Hisab (Flutter, offline)

Personal money tracker for one person on one phone. **No server, no login, no internet permission**
in release builds. Everything is stored on the device: SQLite (Drift) for data, and the Android
Keystore / iOS Keychain for full card numbers and CVVs.

## What it shows

Three headline numbers on Home:

1. **Stocks & MF**: sum of all mutual funds and stocks (current value if you set one, else invested)
2. **Cash in banks**: sum of all bank balances
3. **Total**: 1 + 2

Credit-card dues and loans outstanding are shown separately and are **not** subtracted from the
total.

Tabs: **Home** (totals, allocation bar, this month's spent vs added, card dues, recent),
**Activity** (month-by-month list with filters), **Wealth** (funds + stocks, SIPs),
**Loans** (each loan's outstanding, rate, EMI, EMIs left, payoff date, interest left, yearly
repayment plan, EMI / prepayment recording, and an EMI calculator), **Vault** (all bank, card and loan
accounts; one "Show all details" fingerprint check reveals account numbers, card numbers, expiry and
CVV with copy buttons, and hides them again after 2 minutes or when you leave the tab).

**Split** (Splitwise-style, all offline): friends and groups (trip, home, couple…); expenses paid by
one or several people and split equally, by exact amounts, percentages, shares or adjustment;
balances per friend (across all groups) and per group; "simplify debts" suggests the fewest payments;
settle up; copy a reminder message; group spend and your share; activity feed; and **money given /
taken** (lend/borrow) with an optional return date. Any of these can also be recorded in your own
bank/card (`SplitRepo._linkEntry`), off by default because bank SMS usually record it already.

## How balances move

Every entry moves money `from → to`:

| Entry | Effect |
|---|---|
| Spend (bank) | bank balance − amount |
| Spend (card) | card dues + amount |
| Add money | bank balance + amount (or card dues − amount for a refund) |
| Card bill | bank − amount, card dues − amount |
| Transfer | bank A − amount, bank B + amount |
| Invest | fund/stock invested + amount (bank − amount if paid from a bank) |
| Loan EMI | loan outstanding − (amount − interest part); bank − amount if paid from a bank |

Deleting or editing an entry reverses its effect first.

**Auto-spend (Android):** a Kotlin receiver (`android/.../sms/`) keeps only bank SMS that contain an
amount and a debit/credit word (OTPs dropped), queuing them even while the app is closed. When the
app opens or resumes, Dart parses them (`lib/sms/`) and records each one:

- matched by the account/card's last digits → applied to that bank or card (if the bank SMS shows an
  available balance, that figure replaces the running total)
- older than the balance you last typed for that account → kept as **history**, balance untouched
- no match → **Needs review** (banner on Home) until you pick the account
- the two SMS of a card payment (bank debit + card credit) are merged into one entry
- each SMS is applied once (SHA-256 hash; the SMS text itself is never stored)

**Payment app notifications (Android):** with Notification access granted
(Settings → Auto-tracking setup), `PaymentNotificationListener.kt` queues notifications from Google
Pay, PhonePe, Paytm, CRED, BHIM, Amazon Pay and bank apps that look like a completed payment. They're
parsed like SMS (`lib/sms/notification_parser.dart`). A payment seen as both an SMS and a notification
within 30 minutes is counted once (the second one only fills in the account). Each payment app can
have a default account for notifications that don't name one.

**WhatsApp:** with Notification access, WhatsApp messages are read only from chats named after a
bank or a known app (Swiggy, Zepto, Amazon, IRCTC…); personal and group chats are dropped in memory
(`PaymentNotificationListener.WHATSAPP_BUSINESS`). Entries remember every source they were seen from
(`entries.seen_via`), so an SMS, a payment-app notification and WhatsApp messages for one payment
count once.

**No duplicates** (`Ledger.findTwin`): a captured payment is dropped as a copy when it has
- the same text as an SMS already seen (hash of the text only, so the live SMS, the inbox copy from
  "Import past SMS" and a pasted copy all match);
- the same UPI / bank reference number as an existing entry;
- the same amount and direction as an automatic entry from a *different* sender (bank code or app;
  each WhatsApp chat counts separately) within 30 minutes, or as something you entered yourself
  (manual, split, loan, SIP) within 6 hours, with the same account when both are known.

A second copy only fills in missing details (merchant, the real account, the bank for an auto SIP).
Accounts guessed from a payment app's default can be corrected by a later SMS. Two messages from the
same sender are two payments. Adding an entry by hand warns when it looks already recorded, and
Settings → Find duplicate payments (also a Home banner) lists any suspicious pairs to remove.

**App-spend engine** (`classifyApp` in `lib/data/apps.dart`, stored in `entries.app`): each captured
payment is tagged with its app from, in order, your learned merchant rules, the merchant name, the
*full* message text (so "RAZORPAY … SWIGGY" counts as Swiggy), and the notifying app. The apps' own
order notifications (Swiggy, Zomato, Zepto, Blinkit, Amazon, Flipkart, Myntra, Meesho, Snapmint,
Ownly, FirstClub, Uber, Rapido, Goibibo, IRCTC, District, BookMyShow) are read too: alone they are
recorded for App Spends without changing balances; when the bank SMS / UPI notification arrives it
becomes that payment (counted once). Tag a payment's app by hand (Activity entry → App, or App Spends
→ "which app?") and every payment to that merchant follows, now and later (`appRules` pref).
Settings → Re-scan SMS for app spends re-reads 180 days of SMS to fill in missed apps (also run once
automatically).

**Start over** (Settings) reloads the starting data after saving a copy to app storage; **Undo start
over** brings it back.

**App Spends** (Activity → App Spends): spend per app this month, grouped into shopping & pay later,
food delivery, quick commerce, rides, travel bookings and movies & events, with order counts, average,
refunds and change vs last month. Ranges: month (browse with the header arrows or tap a bar in the 6-month trend), 3 / 6 months,
this year, all time, each compared with the period before. Past months come from the one-time
180-day SMS import on first launch (history only: balances unchanged; old SMS that match no account
are kept as history instead of going to Needs review). Apps are recognised from merchant names (`lib/data/apps.dart`,
brand and company names such as "Bundl" → Swiggy, "Kiranakart" → Zepto), which also sets the category.

**Card details:** Vault → Paste card details takes rows copied from your notes (number, MM/YY,
CVV), matches them to saved cards by last 4 digits and stores them in the keystore.

**Auto SIP:** a fund with a SIP amount and SIP day gets that amount added to "invested" once a month,
on or after the SIP day, when you open the app.

## Your data

- `assets/seed/seed.json` (git-ignored) is loaded on the **first launch only**. It has no card
  numbers or CVVs, because files inside an APK can be read by other apps.
- `private/hisab-full-import.json` (git-ignored) is the same data **with** card numbers and CVVs.
  To add just the card numbers/CVVs without touching anything else: copy it to the phone, then
  **Vault → Show all details → Import from file** (or **Settings → Import card numbers & CVV**),
  then delete the file from the phone.
- **Settings → Export backup** writes a JSON file (card secrets only if you tick the box). Data lives
  only on this phone, so export now and then.

## Develop

```sh
flutter pub get
dart run build_runner build                 # Drift codegen (lib/data/database.g.dart)
flutter analyze
PATH="$PWD/tool/xcrun-shim:$PATH" flutter test
flutter build apk --release                 # build/app/outputs/flutter-apk/app-release.apk
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

`tool/xcrun-shim` works around this Mac's Rosetta toolchain (`objective_c` native-asset hook).

## Layout

```
lib/
  main.dart, app.dart        bootstrap: seed on first launch, auto SIP, drain SMS on resume
  core/                      money (paise ints), dates, theme
  data/                      database (Drift), ledger (all balance logic), backup, seed,
                             card_secrets (keystore), categories, providers (Riverpod)
  sms/                       bank SMS parsers, MethodChannel, sync
  ui/                        home, activity, wealth, vault, entry, forms, settings, lock, widgets
android/app/src/main/kotlin/dev/hisab/hisab/sms/   SMS capture (receiver, filter, queue)
test/                        ledger, SMS parsers, money, app smoke test
```
