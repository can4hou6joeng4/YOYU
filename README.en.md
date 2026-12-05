# YOYU

[简体中文](README.md) · [Demo](#demo) · [Run from source](#run-from-source)

**Know how much you can spend today. Save a little for what you want next.**

YOYU is a local-first daily budget and wishlist app for iPhone. It turns the balance you have until your next payday into a daily allowance, so you can decide what to spend today without managing a spreadsheet.

Built with SwiftUI, SwiftData, and WidgetKit for iOS 26 or later. The app interface is in Simplified Chinese.

## Demo

![iPhone simulator demo showing setup, the daily budget, quick expense entry, the wishlist, and spending trends](docs/media/demo.gif)

[Daily budget screenshot](docs/media/home.webp) · [Spending trends screenshot](docs/media/trend.webp). The demo uses synthetic data; new installs start with an empty ledger.

## What you can do

- **See today's spending allowance** based on your balance, next payday, and planned savings.
- **Log expenses and income** with a numeric keypad and optional tags. Review or refund expenses and see spending trends over 7 days, 14 days, or the current pay cycle.
- **Save for a purchase** by setting aside a fixed daily amount or whatever is left of today's allowance. Track how many days it will take to reach your goal.
- **Track cost per day of ownership** for things you already own, without counting the purchase as a new expense.
- **Check your budget from the Home Screen.** The small widget shows today's allowance, and the medium widget includes a keypad. Sync between the widget and the app requires matching shared-storage entitlements; see the [developer guide](docs/development.md#小组件与共享权限).

## Run from source

This repository provides source code, not an App Store download or a signed installer. To try it, use a Mac with compatible Xcode, an iOS 26+ iPhone simulator, and [XcodeGen 2.46.0](https://github.com/yonaskolb/XcodeGen/releases/tag/2.46.0).

```bash
git clone https://github.com/can4hou6joeng4/YOYU.git
cd YOYU
xcodegen generate
open YOYU.xcodeproj
```

In Xcode, select the `Yoyu` scheme and an iPhone simulator, then press Run. The simulator does not require the original developer's signing account. For physical-device signing or automated tests, see the [developer guide (Chinese)](docs/development.md) and [GitHub Actions results](https://github.com/can4hou6joeng4/YOYU/actions/workflows/ci.yml?query=branch%3Amain).

## Privacy and contributions

No account is required, and the ledger stays on the device without CloudKit sync. Optional AI-generated covers are off by default in the public build and may use network services when enabled. See the [privacy notes (Chinese)](docs/privacy.md).

YOYU is licensed under [GPL-3.0-only](LICENSE). See the [contribution guide](CONTRIBUTING.md) for changes and bug reports, or the [security policy](SECURITY.md) for private vulnerability reporting.
