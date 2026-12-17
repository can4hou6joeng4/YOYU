# 开发与验证

## 工具链

当前本地已验证：Xcode 27.2、Swift 6、XcodeGen 2.46.0、iPhone 17 Pro／iOS Simulator 26.5。部署目标为 iOS 26.0+，仅 iPhone；Swift 严格并发模式为 `complete`。

1. 安装 Xcode 并选择 Command Line Tools，核对 `xcodebuild -version`。
2. 在 Xcode 的 Components 设置中安装兼容的 iOS Simulator。
3. 从 [XcodeGen 2.46.0 发布页](https://github.com/yonaskolb/XcodeGen/releases/tag/2.46.0)取得工具，遵循上游安装说明，运行 `xcodegen --version` 核对版本。

CI 使用该发布版的 `xcodegen.zip`，SHA-256 为 `4d9e34b62172d645eed6457cac13fc222569974098ef4ee9c3368bedf0196806`。工作流在解压前校验；不要用来源不明的工具包替换。

`project.yml` 是工程事实来源。添加／删除源文件、资源或修改构建设置后运行 `xcodegen generate`；生成的 `YOYU.xcodeproj` 不入库。

## 测试

```bash
./scripts/test.sh

# 明确选择一个本机已有、可供测试重置的模拟器
YOYU_DESTINATION='platform=iOS Simulator,name=iPhone 17 Pro,OS=26.5' \
  ./scripts/test.sh

# 仅运行单元测试
./scripts/test.sh -only-testing:YoyuTests
```

默认选择器只从已安装、可用的 iOS 26+ iPhone 中选择目标，优先 iPhone 17 Pro 和较新的 runtime，然后优先已启动设备；不安装 runtime 或创建新设备。没有合适目标时明确失败，首次运行可能等待模拟器启动。

完整验证覆盖 22 个 Swift Testing 单元测试、2 个 XCUITest 流程。UI 测试使用 `--uitest-reset` 重置所选模拟器中的 YOYU 数据，并关闭 AI；不要用保存真实账本的模拟器。测试会在真实 App 界面中完成引导、记账、标签、攒愿、旧物、滚动删除、趋势、退款与隐私隐藏操作。

脚本只清理自身创建且带 `.yoyu-managed` 标记的 `artifacts/reports/verification/`，不清理其他报告或已有 Archive。结果为 `Tests.xcresult` 和 `test.log`；编译缓存位于 `artifacts/debug/DerivedData/`。

UI 测试默认只保存 `.keepAlways` XCTest 截图附件，查看方法：

```bash
open artifacts/reports/verification/Tests.xcresult

# 指定一个新的导出目录；先检查目标，避免混入旧截图
xcrun xcresulttool export attachments \
  --path artifacts/reports/verification/Tests.xcresult \
  --output-path artifacts/debug/exported-attachments
```

额外 PNG 输出是可选项：为 **UI 测试 Runner 进程**设置 `YOYU_VISUALS_ROOT`。在命令行 Xcode 中可用 `TEST_RUNNER_YOYU_VISUALS_ROOT` 传递；输出限定到父目录下的 `yoyu-ui-visuals/<Runner UUID>/`，各 Runner 不互相覆盖或清理。调用方生成新交付截图前应检查并清理上次自己的输出，测试不会删除任意目录。通常直接导出 xcresult 附件更方便。

## 资源与公开构建

公开 App 使用代码绘制的语义封面，并沿用已打包版本的 AppIcon，不需要其他设计参考图或球拍照片。AppIcon 是明确保留的公共资源例外。XcodeGen 显式排除 `LocalAIConfig.plist` 与旧内置照片；即使文件仍在本机，也不应进入资源复制阶段。

公共文件集的验收必须从干净目录进行：复制已核对的公共源码，不复制 `.git`、私人目录、未跟踪配置或旧产物，然后重新生成工程和运行完整测试。不要把“本机能构建”当成“无私人依赖”。

构建后检查已知禁止文件：

```bash
python3 -I scripts/check-public-bundle.py \
  artifacts/debug/DerivedData/Build/Products/Debug-iphonesimulator/Yoyu.app
```

该脚本只检查已知禁止文件名，不替代凭据、依赖或 Git 历史审查。

## 真机与无签名构建

模拟器测试不要求原作者的 Apple Developer Team。真机运行需使用自己的账号与签名配置，按需修改 Bundle Identifier；App、Widget extension 与 UI 测试中的 bundle ID 要保持一致。不要把 Team、证书、描述文件或密钥提交到仓库。

无签名 Release 编译只验证设备目标的可编译性，不能证明真机可安装，也不验证共享权限：

```bash
xcodegen generate
xcodebuild -project YOYU.xcodeproj -scheme Yoyu \
  -destination 'generic/platform=iOS' -configuration Release \
  -derivedDataPath artifacts/debug/ReleaseDerivedData \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build

python3 -I scripts/check-public-bundle.py \
  artifacts/debug/ReleaseDerivedData/Build/Products/Release-iphoneos/Yoyu.app
```

公开二进制前，另行完成签名、安装、隐私和 GPL 对应源码检查。不同分发渠道的附加条款与 GPL 的兼容性需单独核对；本项目不承诺已经符合 App Store 分发条件。

## 小组件与共享权限

`project.yml` 当前没有替贡献者注册 App Groups 或配置签名 entitlements。共享存储尝试可用的 App Group／Keychain access group，再回退到各进程的本地目录。

**本地沙盒回退不等于 App 与 Widget 互通。** 若要使用桌面直录同步，需要在自己的开发者配置中为 App 与 Widget 启用一致的共享权限，并检查 `WidgetSnapshotStore` 使用的标识与实际 provisioned entitlements 相符。

目前模拟器构建与存储单元测试可以验证代码逻辑，但不能证明独立 Widget 进程或真机共享权限正确。正式发布前需实际在 Widget 输入，打开 App，确认持久化流水、额度变化和重复消费保护；未完成时不要宣传为已验证能力。

## CI 的边界

`.github/workflows/ci.yml` 定义 macOS runner 上的生成、构建、测试和产物检查，复用本地脚本。它会使用 runner 自带的 Xcode 与兼容模拟器；缺少工具或 runtime 时失败，不静默省略核心检查。测试前选择单一设备并等待 `simctl bootstatus` 完成，把相同 destination 传给测试脚本。

CI 无论成功或失败均尝试保留 `Tests.xcresult`、`test.log` 和 runner 模拟器启动日志到 GitHub Actions 附件，3 天后过期；不上传整个 DerivedData 或本机私人目录。测试仅使用合成数据。流水滚动测试保留拖动前后截图与触点几何信息，仍要求上下位移超过 20pt；仅当第一次拖动位移为 0 时补发一次并记录，用于容忍 CI 合成事件丢失，不能据此认定产品手势已修复。标签删除确认同样只在按钮 4 秒后仍可点击（说明首次点击无效）时补点一次并保留诊断附件，不是对弹层卡住的容错。

`scripts/test.sh` 为 `xcodebuild` 启用失败后自动重试一次（`-retry-tests-on-failure -test-iterations 2`）。因此绿色结果表示最终迭代通过，不代表首次迭代从未失败；排查不稳定测试时仍需查看保留的日志与 `xcresult`。

首次远端运行使用 Xcode 26.6／iOS Simulator 26.5，与本地 Xcode 27.2 不同；本地通过不能证明其他工具链下 UI 行为一致。

本地执行对应命令不等于远端 CI 已通过。只有工作流实际运行成功后才启用状态徽章或必需检查。公共仓库使用免费标准 runner；私人仓库或账户额度不足时可能计费，启用前先核对费用与预算，不选择 large／xlarge runner。

## 文档静态页面

`docs/index.html` 是仓库内静态引导页入口，主题页位于 `daily-budget-app/`、`offline-expense-tracker-iphone/`、`wishlist-savings-app/` 与 `owned-items-cost-per-day/`。页面只使用本地 CSS、SVG 与现有合成截图，不加载外部字体、脚本或统计服务；FAQ 与正文必须与 `docs/` 中的事实边界一致。

本地预览时在 `docs/` 运行 `python3 -m http.server`，逐页检查导航、图片、FAQ 与移动端布局。正式站由 Cloudflare Pages 项目 `yoyu` 发布，绑定 `https://yoyu.bobochang.cn/`；`canonical`、Open Graph、JSON-LD、`sitemap.xml`、`robots.txt` 与 404 页均以该域名作为唯一对外地址，更新域名时需同步替换并重新发布。

不要直接上传整个 `docs/`。`docs/archive/` 是本地保留的设计档案，已被 `.gitignore` 忽略，不属于公开产物；Cloudflare Pages 直传不会自动应用仓库忽略规则。发布时应按白名单组装临时目录，仅包含 `index.html`、`404.html`、`favicon.svg`、`style.css`、`robots.txt`、`sitemap.xml`、`llms.txt`、IndexNow 验证文件、`media/` 与四个主题页目录，再部署该目录：

```bash
STAGE="$(mktemp -d /tmp/yoyu-pages.XXXXXX)"
cp docs/index.html docs/404.html docs/favicon.svg docs/style.css \
  docs/robots.txt docs/sitemap.xml docs/llms.txt \
  docs/2de6acdfb6f14a8aa54839827c4ca9be.txt "$STAGE/"
cp -R docs/media docs/daily-budget-app docs/offline-expense-tracker-iphone \
  docs/wishlist-savings-app docs/owned-items-cost-per-day "$STAGE/"
npx --yes wrangler@4.169.1 pages deploy "$STAGE" --project-name yoyu --branch main
```

根目录的 `2de6acdfb6f14a8aa54839827c4ca9be.txt` 是公开的 IndexNow 主机验证文件，不属于秘密凭据，不要删除。站点部署后可将 sitemap 中的规范 URL 提交到 `https://api.indexnow.org/indexnow`：`host` 为 `yoyu.bobochang.cn`，`keyLocation` 指向该验证文件；HTTP 200 或 202 表示通知已被接受。IndexNow 是变更通知渠道，不替代 `robots.txt` 与 sitemap，也不保证搜索引擎立即收录。

Cloudflare Pages 可能在部署后最长一周内继续从边缘缓存返回已移除的非 HTML 资源。为避免 `docs/archive/` 等本地私有或历史路径被残留缓存重新暴露，`bobochang.cn` Zone 上维护一条仅作用于 `yoyu.bobochang.cn` 的 WAF Custom Rule：命中 `/archive`、`/archive/*`、`/.nojekyll`、`/.assetsignore`、`/assets.md`、`/development.md`、`/faq.md`、`/faq.en.md`、`/first-day.md`、`/first-day.en.md`、`/privacy.md`、`/privacy.en.md` 与 `/verification.md` 时在 Pages 缓存之前执行标准 `block`（免费套餐不支持自定义响应，返回 403）。不要删除该规则；若迁移域名，需在新 Zone 重建。正常站点路径不命中该规则并保持纯静态直出。

发布后需确认退役路径在正式域名为 403、正常页面为 200、`yoyu-6ed.pages.dev` 上退役路径为 404，且公开仓库外的本地文件没有进入 Pages 部署。`sitemap.xml` 可在首次上线后提交至搜索引擎；当前主题页面向英文搜索，中文入口继续使用 README 与 `docs/` 中文文档；后续如新增中文静态页，需补 `hreflang` 与对应 sitemap。
