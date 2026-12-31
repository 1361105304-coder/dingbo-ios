# 盯播（DingBo）— iOS 端 UI 与全部交互

把直播链接粘贴进来 → App 内嵌网页打开直播间 → 盯着「开播 / 下播」→ 下播后全屏响铃 + 震动。
本目录是 **SwiftUI 工程源码**：UI 与交互、页面状态检测（注入脚本 + JS↔原生桥 + 状态机）、应用内网页登录、本地持久化都已写完；剩下的只有真机校准和铃声文件（见文末）。

## 目录结构
```
ios/
├── project.yml                  # XcodeGen 工程描述（可选）
├── README.md
└── DingBo/
    ├── App/DingBoApp.swift      # @main 入口
    ├── Models/Models.swift      # 平台（含登录页地址 / 登录 Cookie 名）、状态、直播间、设置、链接解析
    ├── Services/
    │   ├── AlarmPlayer.swift    # 循环响铃 + 持续震动（前台有效）
    │   ├── LiveDetector.swift   # 检测配置 + 注入脚本（WKUserScript 源码）+ 信号模型 + 标题解析
    │   └── WebRules.swift       # 共享“不跳出 App”规则（平台 scheme + App Store 域名）
    ├── State/AppStore.swift     # 全局状态 + 状态机 + 检测日志 + 本地持久化（UserDefaults JSON）
    ├── Theme/Theme.swift        # 颜色、PlatformAvatar、StatusPill、PrimaryButton、LargeHeader
    └── Views/
        ├── RootView.swift       # TabView（监控/账号/设置）+ 全屏闹钟浮层
        ├── HomeView.swift       # 首页：列表 / 空态 / 卡片 / 更多菜单
        ├── AddRoomSheet.swift   # 添加直播间：粘贴、示例、识别结果、开始监控
        ├── RoomView.swift       # 直播间：地址栏 + WKWebView + 检测面板 + 检测日志 + 模拟控制
        ├── LiveWebView.swift    # 直播间 WKWebView（内嵌播放、自动播放、拦截跳 App、注入脚本、桥、立即检测）
        ├── AccountsView.swift   # 账号：各平台登录态
        ├── LoginView.swift      # 应用内登录页：地址栏 + 平台登录网页 + 状态 + 手动完成
        ├── LoginWebView.swift   # 登录 WKWebView（轮询 Cookie 自动识别登录态）
        ├── SettingsView.swift   # 设置：铃声/震动/全屏闹钟/铃声选择/检测频率/确认延迟/清空/恢复示例
        └── AlarmView.swift      # 下播全屏闹钟
```

## 怎么跑起来

**方式 A：Xcode 手动建工程（最稳）**
1. Xcode → File → New → Project → iOS → App，Product Name 填 `DingBo`，Interface 选 SwiftUI，Language 选 Swift，最低系统 iOS 17。
2. 删掉模板生成的 `ContentView.swift` 和 `DingBoApp.swift`。
3. 把 `ios/DingBo/` 里的 **App、Models、State、Services、Theme、Views** 六个文件夹整体拖进工程（勾选 Create groups + Copy items if needed）。
4. 选模拟器或真机运行。真机需要在 Signing & Capabilities 里选自己的 Team（免费 Apple ID 也能跑，7 天有效）。

**方式 B：XcodeGen 一条命令生成工程**
```bash
brew install xcodegen
cd ios
xcodegen generate
open DingBo.xcodeproj
```
（或者 `xcodebuild -project DingBo.xcodeproj -scheme DingBo -destination 'generic/platform=iOS' archive` 出包）

## 已经做完的操作（对照原型）
- 首页：空的引导态、直播间卡片、状态胶囊（等待开播 / 直播中 / 确认下播… / 已下播）、实时计时、右上角登录态提示、更多菜单（打开 / 重新盯播 / 删除）
- 添加直播间：粘贴、从剪贴板、5 个平台示例文案、自动识别平台、不支持平台的报错、识别结果卡片（房间号 / 打开方式 / 检测内容 / 登录提示）
- 登录（已换成真实网页）：`LoginView` 里是平台自己的登录网页（`LoginWebView`，与直播间共用 `.default()` 数据存储）；每 1.5 秒查一次 Cookie，命中登录 Cookie 名（抖音 `sessionid`、小红书 `web_session`、淘宝 `unb` 等）就自动完成并返回；识别不到可点“我已完成登录”手动兜底；登录页同样拦截“打开 App”跳转
- 持久化（新）：直播间列表、设置、各平台登录标记用一份 JSON 存进 `UserDefaults`，每次改动自动保存；重启时上次停在“直播中 / 确认中”的房间会回到“等待开播”，等页面信号重新判定；设置页可“恢复示例数据”
- 直播间：WKWebView 打开 H5 直播间；地址栏显示“已拦截跳转 App”；检测面板（三阶段进度）；底部“检测日志”一行实时显示最近一次页面信号 + “立即检测”按钮；模拟控制（主播开播 / 主播下播 / 重置）在没有真实页面时手动走状态机；页面要求登录时底部弹出“去登录”提示条
- 检测（新）：注入脚本定时读页面 → 回传状态 → 状态机驱动开播/下播；页面标题变化会自动把占位主播名换成真实主播名
- 下播闹钟：全屏渐变 + 铃铛动画 + 直播时长 / 开播时间 + 循环铃声 + 持续震动 + 停止提醒 / 5 分钟后再提醒
- 设置：铃声、震动、全屏闹钟开关；三种铃声选择；检测频率 2/5/10 秒；确认延迟 3/5/10 秒；清空已下播直播间；恢复示例数据

## 检测是怎么做的（已接入）

```
WKUserScript（DetectorScript.detectorTemplate，按平台替换配置 JSON）
  每 2 秒：收集可见文本 → 找主视频播放状态 → 扫页面内嵌数据 → 得出 state
  state 变化或每 5 秒心跳 → window.webkit.messageHandlers.dingbo.postMessage
  → ScriptMessageProxy → LiveWebView.Coordinator → LiveSignal
  → AppStore.applySignal 状态机 → 更新房间状态 / 确认倒计时 / 触发闹钟
```

**三层判定（互相纠错，宁可不报也不误报）**

| 信号 | 怎么取 | 作用 |
|---|---|---|
| 主视频 | 视口内面积最大的 `<video>` 且 ≥ 22% 视口、`!paused && currentTime > 0.3` | 在播 = 直播中；暂停且无结束文案 = 无信号（不误报下播） |
| 可见文本 | TreeWalker 遍历可见文本节点，**跳过聊天/弹幕区**（`ignoreSelectors`） | 结束文案“直播已结束 / 已下播…”；未开播文案“暂未开播…”。跳过聊天区是为了防止观众刷“下播”误触发 |
| 内嵌数据 | 抖音：`__INIT_PROPS__ / RENDER_DATA / application/json` 里的 `"status":2`（直播中）/ `"status":4`（已结束），要求带 roomId 等房间字段 | 文本与画面冲突时（结束文案 + 推荐小视频在播）作裁决 |

**状态机规则（`AppStore.applySignal`）**

- `等待开播`：只有看到 `live` 才进入 `直播中` 并记 `liveStartedAt`。开播前页面上的“已结束 / 未开播”一律忽略（避免刚添加就误报）
- `直播中`：出现 `ended` 或 `idle`（直播中突然变成未开播也说明本场结束）→ 进入 `确认中`；确认期内又变回 `live` → 取消 `确认中`，回到盯播
- `确认中`：等 `settings.confirmDelay` 秒后仍为 `确认中` → 标记已下播 → `fireAlarm`（全屏 + 铃声 + 震动）
- `已下播`：闹钟被用户点掉后，若 15 秒冷却后再次看到 `live` → 自动开盯下一场
- 页面要求登录（`login`）→ 底部提示条“去登录”，不改变状态
- 闹钟响着的时候，任何信号抖动都不改状态，必须用户手动确认

**真机调参看哪一行**：直播间底部那行日志就是脚本回传的 `state + 命中的规则`，例如：
```
22:53:10  直播中 · 主视频播放中 · video:playing | text:直播中
22:58:02  已下播 · video:paused | text:直播已结束
22:59:40  ⚠️ 检测脚本未就绪：…
```
点“立即检测”可以让页面立刻检测一次（不依赖定时器）。把这行内容发我，就能直接定位要改哪个关键词 / 选择器。

**每个平台改哪里**：`Services/LiveDetector.swift` → `DetectorConfig.make(platform:intervalMs:)`
- `endedKeywords` / `liveKeywords` / `idleKeywords` / `loginKeywords`：文案特征，优先级按数组顺序
- `ignoreSelectors`：不算数的区域（聊天、弹幕、评论）
- `hideSelectors`：要藏掉的“打开 App / 下载 App”浮层
- `scanPageData`：是否扫页面内嵌数据（目前只对抖音开）

> 判定脚本已用假 DOM 跑过 9 个分支（直播中 / 已下播 / 卡顿 / 聊天区刷“下播” / 未开播 / 空页面 / 要登录 / 推荐小视频在播 等），全部通过。但**真实平台页面的 DOM 在真机上一定还要校准一次**，所以留了日志行。

## 登录是怎么做的

| 平台 | 登录页地址（`LivePlatform.loginPageURL`） | 自动识别用的 Cookie 名（`loginCookieNames`） |
|---|---|---|
| 抖音 | `www.douyin.com` | `sessionid` / `sessionid_ss` / `sid_tt` |
| 快手 | `www.kuaishou.com` | `passToken` / `kuaishou.web.cp.api_st` |
| 小红书 | `www.xiaohongshu.com/login` | `web_session` / `galaxy_creator_session_id` |
| 天猫 | `login.taobao.com/member/login.jhtml` | `unb` / `_l_g_` |
| 视频号 | 不支持（只能在微信内看） | — |

- 自动识别只是“加速”：Cookie 名对不上时点底部“我已完成登录”一样能过，不影响流程
- 退出登录只清掉 App 里的“已登录”标记，不清平台 Cookie；真要退出平台账号，需要到 iOS 设置 → Safari 存储里清数据（或重装 App）
- 改了 Cookie 名之后，`LoginWebView` 每秒 1.5 次轮询会立刻生效，无需重启

## 数据存在哪

- `UserDefaults` 键 `dingbo.state.v1`，内容是 `{ rooms, settings, loggedIn }` 的 JSON
- 平台 Cookie / 登录态在 `WKWebsiteDataStore.default()`，和直播间网页共用
- 设置页底部“恢复示例数据”会清掉 `dingbo.state.v1` 并回到两个示例直播间（平台 Cookie 不删）

## 还没做的
1. **铃声文件**：把 `alarm.mp3` 拖进工程 Bundle，`AlarmPlayer` 会自动循环；没有文件时用系统音兜底。
2. **真机校准**：第一次装的当天，按上面“真机调参看哪一行”的方法核对一遍各平台的检测日志。
3. **注意**：App 必须保持前台运行（这也是当前方案的约定）；锁屏或切走后系统会挂起 WebView。

## 打包成 IPA（自用自签）
- 免费 Apple ID：Xcode 连真机 Run 即可（7 天）；或 Archive → Distribute App → Development 导出 ipa，再用 Sideloadly / AltStore 重签。
- 付费账号（$99/年）：可直接 Ad Hoc 分发（收集 UDID，每类设备 100 台）或 TestFlight（90 天）。
- **没有 Mac**：见仓库根目录 `打包IPA清单.md`；云端编译脚本在 `.github/workflows/build-ipa.yml`（GitHub Actions `macos-26` 出无签名 IPA → Windows 上用 Sideloadly 签装）。
