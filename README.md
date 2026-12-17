[![iOS 验证](https://github.com/can4hou6joeng4/YOYU/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/can4hou6joeng4/YOYU/actions/workflows/ci.yml)
[![License: GPL-3.0-only](https://img.shields.io/badge/license-GPL--3.0--only-blue.svg)](LICENSE)
[![iOS 26.0+](https://img.shields.io/badge/iOS-26.0%2B-lightgrey.svg)](https://developer.apple.com/ios/)
[![Swift](https://img.shields.io/badge/Swift-SwiftUI%20%7C%20SwiftData%20%7C%20WidgetKit-orange.svg)](https://swift.org/)

# YOYU

[English](README.en.md) · [在线指南（英文）](https://yoyu.bobochang.cn/) · [项目速览](#项目速览) · [演示](#演示) · [第一天上手](docs/first-day.md) · [常见问题](docs/faq.md) · [从源码运行](#运行与测试)

**把预算缩小到今天，把想要的东西慢慢留下。**

YOYU 是一款**开源、本地优先**的 iPhone 每日预算与记账应用。它把周期余额换算成「今天还可花」，并提供攒愿与旧物记录；无需账号，核心记账可离线使用。

SwiftUI · SwiftData · WidgetKit · iOS 26.0+ · GPL-3.0-only

## 项目速览

| 项目 | 现状 |
| --- | --- |
| 平台与语言 | iPhone，iOS 26.0+，简体中文界面 |
| 开源许可 | GPL-3.0-only |
| 数据与网络 | 本地 SwiftData，无需账号，CloudKit 同步关闭；无广告或统计 SDK；AI 封面默认关闭，开启后相关能力可能联网 |
| 安装方式 | 当前仅提供源码，使用 Xcode 构建；暂无 App Store 版或签名安装包 |

## 演示

以下动图与截图由 UI 测试使用合成数据生成，不含真实账本或个人信息。

![YOYU 流程演示：引导、首页、快速记账、物志与支出趋势](docs/media/demo.gif)

| 首页 | 支出趋势 |
| --- | --- |
| ![首页](docs/media/home.webp) | ![支出趋势](docs/media/trend.webp) |

## 能做什么

- **今日预算**：按周期余额、发薪日和预留计划计算今天可花的金额；支持未来起始日与尚未开始的周期。
- **快速记账**：纯小数数字键盘，支出／收入切换，可选标签；流水支持详情、退款、左滑删除和长按改签。
- **攒愿**：设置目标与每日留存金额，选择「定额留」或「余全攒」，查看预计完成时间，也可即时拨入今日余钱。
- **旧物**：记录价格与购入日期，按自然日计算持有天数和日均成本，不再次扣减账本余额。
- **物志展示**：瀑布流／列表切换，本地相册封面与代码绘制的语义占位封面。
- **支出趋势**：近 7 天、近 14 天与本周期净支出；退款回写原记账日，隐私隐藏同步影响趋势展示。
- **桌面小组件**：2×2 概览与 4×2 数字键盘。独立进程的数据互通需要正确配置共享权限，见[开发指南](docs/development.md#小组件与共享权限)。

首次安装没有演示账本，不要求登录。主题随系统明暗切换；数据不使用 CloudKit 同步。当前版本已完成本地构建、自动化回归与真机验证；具体验证边界见[验证状态](docs/verification.md)。

## 适合谁
- 希望把月度预算落实到「今天还能花多少」的人。
- 想用纯数字键盘快速记账、少填表单的人。
- 需要同时记录心愿储蓄和已有物品持有成本的人。
- 偏好本地存储、少权限、开源可审计工具的人。

## 运行与测试

本仓库提供源码，暂无可直接安装的签名安装包。已验证的开发环境包括 **Xcode 27.2、XcodeGen 2.46.0、iOS Simulator 26.5**。最低部署目标是 iOS 26.0；构建仍需支持源码所用 API 的 Xcode／SDK。

```bash
git clone https://github.com/can4hou6joeng4/YOYU.git
cd YOYU
xcodegen generate
open YOYU.xcodeproj
```

在 Xcode 中选择 `Yoyu` scheme 和 iPhone 模拟器，然后点击运行。模拟器不需要原作者的签名账号。

```bash
# 完整构建 + 单元测试 + UI 测试，自动选择已安装的 iOS 26+ iPhone
./scripts/test.sh

# 或显式指定本机已有的模拟器
YOYU_DESTINATION='platform=iOS Simulator,name=iPhone 17 Pro,OS=26.5' \
  ./scripts/test.sh
```

测试报告保存在 `artifacts/reports/verification/`，该目录不会提交。运行 UI 测试会重置**所选模拟器内 YOYU 的数据**；不要在保存了个人账本的模拟器上运行。

签名、工具版本安装、截图导出与无签名 Release 构建见[开发指南](docs/development.md)。公开源码不需要私人图片、服务密钥或原作者的开发者账号。

## 数据与隐私

预算、流水、计划、旧物和缩略图由 App 保存在设备本地；没有第三方统计或广告 SDK。但「本地优先」不代表所有可选功能绝不联网：

- 公开构建不内置 AI 服务凭据，AI 封面默认关闭。
- 主动开启 AI 封面后，设备可能尝试 Apple ImagePlayground；可用性受设备、地区和系统支持影响，不承诺完全离线。
- 代码保留外部生图渠道实现；具有有效渠道配置的定制版本可能发送物品／心愿名称组成的提示词，并下载返回的图片。

**不要在要分发的 App 中打包 API key。** 详情见[隐私说明](docs/privacy.md)和[安全政策](SECURITY.md)。

## 工程结构

```text
project.yml       XcodeGen 工程事实来源
Yoyu/             SwiftUI App、引导、首页、弹窗与主题
YoyuCore/         预算领域、金额格式化、SwiftData 与 Widget 存储
YoyuWidgets/      WidgetKit 与交互式 AppIntents
YoyuTests/        Swift Testing 单元测试
YoyuUITests/      XCUITest 端到端流程与截图附件
scripts/          构建验证、模拟器选择与公开产物检查
.github/          CI 定义与 Issue / PR 模板
docs/             开发、验证、隐私、素材与演示说明
```

公共文件集不包含早期网页原型、设计参考图或私人配置。运行画面使用合成测试数据，不是设备预置数据。素材边界见[素材说明](docs/assets.md)。

继续阅读：[第一天上手](docs/first-day.md) · [常见问题](docs/faq.md) · [隐私与数据边界](docs/privacy.md) · [验证状态](docs/verification.md) · [开发与验证](docs/development.md) · [素材与演示](docs/assets.md) · [安全政策](SECURITY.md) · [llms.txt（事实摘要）](docs/llms.txt)

## 贡献与许可

先读[贡献指南](CONTRIBUTING.md)。报告问题请提供系统版本、复现步骤和预期结果，不附真实账本、凭据或个人截图。验证范围见[验证状态](docs/verification.md)。

Copyright © 2026 YOYU contributors。项目原创代码、公共文档、保留的 AppIcon 及合成演示采用 **GNU GPL v3，仅第 3 版（`GPL-3.0-only`）**，见完整 [LICENSE](LICENSE)。软件不提供担保；分发修改版本或二进制时需履行许可对应义务。第三方系统资源不因此重新授权。

版本历史由正式发布后的 GitHub Releases 承载，不在 README 中维护逐版本日志。
