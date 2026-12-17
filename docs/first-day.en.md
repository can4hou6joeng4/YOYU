# First day: how much can I spend today?

When you open YOYU for the first time, the ledger is empty. This walkthrough uses fictional amounts: **Balance** is how much is left in the ledger, and **Today's available** is today's budget minus today's spending, planned reserves, and manual deposits. To follow along, use a blank iPhone simulator; no real ledger is needed. The app interface is in Simplified Chinese, so the original labels appear in parentheses.

## 1. Set your balance and payday

On the onboarding screen, set **Current remaining available balance** (`当前剩余可用金额`) to **¥1,000**, **Start date** (`起始日`) to today, and **Next payday** (`下一次发薪日`) to **10 days from today**, then tap **Start** (`开始`).

The Home screen shows **¥100.00** for **Today's available** (¥1,000 ÷ 10 days). Enter the **money you have left before your next payday**, not the salary you expect to receive. If you set the start date in the future, the Home screen first shows **Pending start · estimated daily allowance** (`待开始 · 预计每日可用`).

## 2. Set aside money for a wish

From the Home screen, go to **物志** → **攒愿** and tap **+ 许愿**. Enter `耳机` for the name, **200** for **Target total (yuan)** (`目标总价（元）`), and **20** for **Daily planned deposit (yuan)** (`每日计划存入（元）`), choose **Fixed daily reserve** (`定额留`), and tap **立下**. Back on the Home screen:

- **Today's available: ¥80.00** (¥100 − ¥20). **Planned reserve** (`计划留`) is the portion of today's allowance set aside for the wish.
- **Balance: ¥1,000.00**. Creating the plan does not transfer the ¥20 into the wish immediately; YOYU settles it against available funds when the day rolls over. A manual **Deposit** (`拨入`) immediately moves money from the balance to the wish.

**Save all remaining** (`余全攒`) does not pre-deduct a fixed daily amount. At day-rollover settlement, it uses the available allowance left after fixed-reserve plans are settled.

## 3. Log an expense

Still on the same day, tap **+ 记一笔** on the Home screen, choose **Expense** (`支出`), enter **28.50**, and save. A tag is optional.

- **Today's available: ¥51.50** (¥100 − ¥20 − ¥28.50). This expense reduces today's available amount; it does not recalculate today's ¥100 daily baseline.
- **Balance: ¥971.50** (¥1,000 − ¥28.50). This is different from how much you can still spend today.

After the day rolls over, YOYU recalculates the daily average from the settled balance and remaining days. When payday arrives, the app advances the cycle but does not automatically record your salary as income. After the money arrives, log an **Income** (`收入`) entry manually or calibrate the balance to the actual amount to avoid double-counting.

[Back to the project README](../README.en.md) · [Run from source](../README.en.md#run-from-source) · [Frequently asked questions](faq.en.md) · [Privacy and data boundaries](privacy.en.md)
