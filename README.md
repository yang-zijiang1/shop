# TikTok Shop iOS App（Capacitor 7 / WKWebView）

前台 H5（`https://tiktok.5g.in/`）的 iOS 壳工程，使用 Capacitor 7.6.11 生成的标准 Xcode 工程，所有原生配置、图标、启动图和打包脚本都已就绪。

> **关于 IPA**：iOS 安装包需要用 macOS 上的 Xcode 编译；要装到未越狱 iPhone / 上架，还需 Apple 签名。当前打包环境是 Windows，因此这里交付完整工程 + 两种免费云/本地构建方式：
> 1. **GitHub Actions 免费 macOS 云构建**：产出未签名 IPA（`.github/workflows/ios-unsigned.yml`），在自己电脑用 Sideloadly / AltStore 登录免费 Apple ID 重签安装（7 天有效）。
> 2. **Mac 一键打包**：`tools/build_ipa.sh`，配合 Apple 开发者账号直接产出已签名 IPA（TestFlight / App Store / 真机）。
> 需要签名/上架的正式 IPA 必须有 Apple 开发者团队证书；免费 Apple ID 仅在本地重签时使用。

## 目录结构

```
app-ios/
├── capacitor.config.json       # 站点地址、允许站内跳转的域名、离线页
├── package.json / package-lock.json
├── .github/workflows/ios-unsigned.yml    # GitHub Actions 免费云打包（未签名 IPA）
├── www/
│   ├── index.html              # 占位页（线上站点加载后不显示）
│   └── offline.html            # 断网错误页（ES/EN/中文/ไทย，自动重试）
├── ios/App/
│   ├── App.xcodeproj           # 含共享 scheme「App」
│   ├── App/AppDelegate.swift
│   ├── App/ViewController.swift        # 自定义：启动加载/失败重试覆盖层、侧滑返回、键盘收起、状态栏深浅色
│   ├── App/Info.plist                  # 竖屏、权限说明、ATS 等
│   ├── App/Assets.xcassets             # AppIcon 1024、启动图
│   └── App/Base.lproj/*.storyboard
└── tools/
    ├── build_ipa.sh            # macOS 一键归档 + 导出 IPA
    └── make_ios_assets.py      # 重新生成图标与启动图
```

## 配置

| 项目 | 值 |
| --- | --- |
| 应用名称 | TikTok Shop |
| Bundle ID | `com.tiktokshop.mx` |
| 版本 | 1.0.1（build 2） |
| 最低系统 | iOS 15.0 |
| 设备 | iPhone（竖屏）+ iPad |
| 加载地址 | `https://tiktok.5g.in/` |
| 站内域名 | `tiktok.5g.in`、`*.tiktok.5g.in`、`*.sv-payment.com`、`*.sv-sandbox.com` |
| 离线页 | `www/offline.html`（`server.errorPath`） |

- App 直接加载线上前台，网页后续更新自动生效，无需重新打包；修改站址/图标/权限/原生能力时才需要重打。
- `capacitor.config.json` 的 `server.allowNavigation` 内的域名留在 App 内打开（含 SV Pay 收银台和回跳）；其它链接（WhatsApp、Telegram、邮件、电话、外部网站）交给系统对应 App 或 Safari 打开。
- 前台 `app.css`（v2.8.2 起）已适配 iPhone 顶部刘海/灵动岛安全区（`env(safe-area-inset-top)`），配合 `ios.contentInset: "never"` 全屏显示。
- 原生 `ViewController.swift` 通过注入脚本识别登录/离线页并切换状态栏为浅色文字，其它页面用深色文字；同时开启左右滑动前进/后退与交互式键盘收起。
- `Info.plist` 已包含相机/相册用途说明（用于上传支付凭证）、`ITSAppUsesNonExemptEncryption=false`（便于出口合规）与 `NSAllowsArbitraryLoadsInWebContent=true`（WebView 内可加载 http 图片资源）。

## 方式一：GitHub Actions 免费云打包（无需 Mac）

工程内置了 workflow：`.github/workflows/ios-unsigned.yml`，使用 GitHub 提供的 macOS 15 runner + Xcode 编译并打包出**未签名 IPA**。

### 费用

- **公开仓库**：标准 GitHub-hosted runner（含 macOS）免费，不限分钟数（正常一次打包约 5–10 分钟）。
- **私有仓库**：Free 套餐每月 2000 分钟额度；macOS runner 按 10 倍计费，相当于约 200 分钟/月，仍够打包十几次。

### 使用步骤

1. 在 GitHub 新建一个仓库（想完全免费就选 **Public**）。
2. 把 `app-ios` 目录作为仓库根目录推送（`.github/workflows/ios-unsigned.yml` 必须在仓库根目录的 `.github/workflows/` 下）。
3. 打开仓库 **Actions** → **iOS Unsigned IPA** → **Run workflow**，等待完成。
4. 在该次运行页面底部 **Artifacts** 下载 `TikTokShop-ios-unsigned-<run>.ipa`（约 5–15 MB）。

### 免费装到 iPhone

未签名 IPA 不能直接装到普通 iPhone，需要用自己的 Apple ID 重签：

- Windows / Mac 安装 [Sideloadly](https://sideloadly.io/) 或 [AltStore](https://altstore.io/)，连接手机并登录你的免费 Apple ID，选择下载的 `*-unsigned.ipa` 安装。
- 免费 Apple ID 限制：签名 **7 天有效**（到期需重签）、同时最多 3 个自签 App；首次需在 iPhone「设置 → 通用 → VPN与设备管理」里信任开发者证书，并在 Xcode/工具里开启 Developer Mode（iOS 16+）。
- 免费账号由工具在本地登录并签名，不把 Apple ID/密码交给 GitHub；GitHub Actions 只负责免费编译出未签名包。

### 要已签名 IPA / TestFlight / App Store

需要 **Apple Developer Program（99 美元/年）**，然后使用下面的 Mac 方式一键导出签名 IPA（或把证书、描述文件放入 GitHub Secrets 后在 Actions 里做签名构建）。免费个人 Apple ID 仅适合本机 Xcode 运行或 Sideloadly 重签，不适合放进 CI 自动签名。

## 方式二：在 Mac 上打包 IPA

### 环境要求

- macOS，Xcode 16 或更新版本（Capacitor 7 要求），首次启动后同意许可：`sudo xcodebuild -license accept`
- Node.js 20+、npm
- CocoaPods：`brew install cocoapods`（或 `sudo gem install cocoapods`）
- 在 Xcode → Settings → Accounts 登录你的 Apple ID；在 developer.apple.com 获取 Team ID（10 位字符）

### 一键打包

```bash
cd app-ios
npm ci
DEVELOPMENT_TEAM=ABCDE12345 bash tools/build_ipa.sh
```

脚本会依次执行：`npx cap sync ios` → `pod install` → `xcodebuild archive` → `xcodebuild -exportArchive`，最终产物：

```
../dist/TikTokShop-1.0.1.ipa
```

- `development`（默认）：给已注册 UDID 的测试机安装（Apple Configurator / Xcode Devices）。
- 上架 App Store 或 TestFlight：`DEVELOPMENT_TEAM=ABCDE12345 METHOD=app-store-connect bash tools/build_ipa.sh`，生成的 IPA 用 Xcode Organizer 或 Transporter 上传。
- Bundle ID 如与你的账号冲突：`BUNDLE_ID=com.yourname.tiktokshop DEVELOPMENT_TEAM=... bash tools/build_ipa.sh`（同时需在 Apple Developer 后台注册对应 App ID）。
- 免费个人团队（Personal Team）也可在 Xcode 中直接选择个人团队后 Run 到数据线连接的 iPhone（签名 7 天有效，到期重装）；命令行导出 IPA 需要对应团队的签名配置。

### 用 Xcode 手动打开

```bash
npm ci
npx cap sync ios
(cd ios/App && pod install)
open ios/App/App.xcworkspace
```

打开后选择 `App` scheme → 在 Signing & Capabilities 选择 Team → 选择真机或 `Any iOS Device (arm64)` → Product → Archive → Distribute App → 导出 IPA。之后每次修改 `capacitor.config.json`/www 后重新 `npx cap sync ios` 即可。

### 模拟器免签名编译（验证工程）

```bash
npm ci && npx cap sync ios && (cd ios/App && pod install)
xcodebuild -workspace ios/App/App.xcworkspace -scheme App -configuration Debug \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

## 打开后黑屏 / 无法打开排查（1.0.1 起）

1. 企业签 / 自签应用第一次打开时，iOS 会弹出“未受信任的企业级开发者”。点“取消”后进入 **设置 → 通用 → VPN 与设备管理 → 企业级 App**（旧系统为“描述文件与设备管理”），点对应的开发者/企业证书 → **信任**，再回桌面重新打开 App。不完成这一步，任何企业签 App 都无法启动。
2. 企业证书如果被 Apple 吊销（第三方共享企业签常见），App 会在启动时立即退出/卡住，重新信任也无效。需要换一个有效企业证书重新签名，或使用 Sideloadly/AltStore + 个人 Apple ID 重签（7 天有效），或使用 TestFlight / 开发者证书签名。
3. 1.0.1 起 `ViewController.swift` 增加原生启动覆盖层：加载线上前台期间显示品牌加载动画；18 秒内未加载成功或进入 `offline.html` 时显示“无法连接”说明和“重试”按钮，不再出现纯黑屏；网络恢复后点“重试”即可重新加载 `https://tiktok.5g.in/`。`capacitor.config.json` 的 WebView 背景也从深色改为 `#f4f6f8`，减少加载闪烁。
4. 如果点“重试”仍然失败，先在 iPhone Safari 打开 `https://tiktok.5g.in/` 确认手机网络能访问站点，再检查企业签证书是否有效。

## 图标与启动图

`python3 tools/make_ios_assets.py`（Pillow）会重新生成：

- `ios/App/App/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png`（1024×1024、不透明 RGB，App Store 要求）
- `ios/App/App/Assets.xcassets/Splash.imageset/*.png`（深色品牌启动图，带 Logo 与 “TikTok Shop / Compras globales · Reembolsos”）

## 本机已做的验证

- `npx cap add ios` / `npx cap sync ios` 成功，生成完整的 Xcode 工程与共享 scheme。
- `project.pbxproj` 经 Node `xcode` 解析通过，目标 `App`，`AppDelegate.swift` 与 `ViewController.swift` 均在 Sources 编译阶段，Bundle ID `com.tiktokshop.mx`，版本 `1.0.1`（build 2）。
- `Info.plist` 经 plistlib 解析通过，主 storyboard、启动 storyboard、scheme XML 均解析通过。
- AppIcon 为 1024×1024 RGB 无 alpha；Splash 1x/2x/3x 均已替换为品牌图。
- `.github/workflows/ios-unsigned.yml` 已通过 YAML 解析校验（macos-15 / Node 20 / 免签名 archive + 打包未签名 IPA + artifact 上传）。
- 当前环境无 macOS/Xcode，因此尚未执行 `xcodebuild` 编译和真机/模拟器运行测试；在 Mac 或 GitHub Actions 上按上面步骤即可产出 `.ipa`。
