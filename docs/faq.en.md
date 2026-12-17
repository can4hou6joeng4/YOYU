# Frequently asked questions

[简体中文](faq.md)

Short answers before you try YOYU. Budget math: [first-day example](first-day.en.md). Data boundaries: [privacy and data](privacy.en.md).

## Is YOYU free and open source?

Yes. The public source uses [GPL-3.0-only](../LICENSE) and can be read, modified, and redistributed under that license. The project has no subscriptions or ads. It is source-only for now; see [Run from source](../README.en.md#run-from-source) for build steps.

## Does YOYU need an account or an internet connection?

No account. Budgets, transactions, wish plans, owned items, and cover thumbnails are stored on the device. CloudKit sync is off, and there are no ads or analytics SDKs.

Core bookkeeping works offline. AI covers are off by default; public builds let you try Apple ImagePlayground in Settings, with availability and offline behavior dependent on the device, region, and system. Custom builds configured with an external image service send item or wish names to that service. iOS manages system backups and device migration. See [privacy and data](privacy.en.md).

## Does YOYU connect to my bank or import transactions?

No. YOYU does not connect to bank accounts or read or automatically import bank statements. You enter transactions manually; after App and widget sharing permissions are configured, you can also use quick entry from the widget. Do not enter card numbers or other credentials in notes or tags.

## Does YOYU sync across devices or to the cloud?

YOYU has no built-in cloud or multi-device sync. CloudKit is off, and the ledger, wish plans, owned items, and thumbnails stay on the current device. iOS manages system backups and device migration; they are separate from in-app sync. See [privacy and data](privacy.en.md).

## Which devices are supported?

iPhone, iOS 26.0 or later, with a Simplified Chinese interface. The project is iPhone-only; there is no iPad or Mac app.

## What is the difference between "balance" and "today's available"?

"Balance" is the amount currently available in the cycle; expenses and actual deposits into wish plans both reduce it. "Today's available" starts with the day's budget and subtracts fixed wish-plan reserves, today's spending, and today's manual deposits. Each expense does not immediately recalculate the daily budget from the remaining balance.

With a ¥1,000 balance, 10 days to payday, and a ¥20/day fixed reserve: the daily amount is ¥100 and today's available starts at ¥80. After spending ¥28.50, today's available is **¥51.50** and the balance is **¥971.50**. See the [first-day example](first-day.en.md).

## Does creating a wish plan deduct the balance immediately?

No. Fixed-saving plans reserve part of today's available amount; save-all-remaining plans do not reserve it in advance. Day-rollover settlement or a manual deposit increases the plan's saved amount and reduces the balance. Missed days are settled when the app next loads or refreshes its data. These are bookkeeping allocations; they do not transfer money from a bank account.

## How do refunds affect my budget and spending trends?

Refunds apply only to an existing expense and cannot exceed its remaining refundable amount. A refund increases the current balance. For an expense recorded today, it lowers today's spending and raises today's available amount; for an earlier expense, it recalculates the daily-budget anchor now, which can change today's remaining available amount and later daily allowances. Spending trends use net amounts on the original transaction date, so refunds reduce that expense instead of appearing as new income; a fully refunded expense contributes zero net spending to that day.

## How is the daily cost of an owned item calculated?

Owned items use calendar days, including the purchase day (at least 1 day): `daily cost = purchase price ÷ calendar days held`, rounded to the nearest cent. The daily cost decreases automatically as days pass: a ¥100 item costs ¥100, ¥50, and ¥10 per day on days 1, 2, and 10. Owned items track ownership cost only and never deduct from the ledger balance or create a transaction again.

## What can the widget do?

- Small: today's available amount, days to payday, and remaining progress. Tapping opens quick entry when setup is complete and the cycle is active; otherwise it opens the home screen.
- Medium: implements a 3×4 decimal keypad and pending-entry queue. With sharing permissions configured correctly, the app can import queued entries when it next loads or refreshes its data.

The public project does not preconfigure App Groups or signing entitlements. Contributors must configure matching sharing permissions for the app and widget. Storage tries available App Group / Keychain access before falling back to each process's local directory. **Local fallback does not provide app–widget synchronization.** Sharing between the separate widget process and app, including on a physical device, has not yet been verified. See [widget setup and verification (Chinese)](development.md#小组件与共享权限).

## Can I export my data?

The current interface has no CSV or file export. `YoyuRepository.exportJSON` is available for custom builds. Reset deletes the app-managed local data, so back up anything you need first.

## Is there an App Store version or a prebuilt IPA?

The repository provides neither an App Store link nor a prebuilt IPA; build it with Xcode. See [development and verification](development.md) and [assets](assets.md).

## Why is the app empty on first launch?

YOYU ships no sample ledger. A fresh install starts with the welcome and setup screens, where you enter your balance, start date, and payday. The demo media in the README is generated by UI tests with synthetic data.
