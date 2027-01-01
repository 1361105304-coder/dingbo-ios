# 盯播（DingBo）2.0 — iOS 屏幕识别版

把安卓 1.2.0 的「读屏 OCR」方案搬到 iOS：用系统屏幕广播拿到直播间画面 → 本机 Vision 文字识别 → 规则匹配「直播已结束 / 已下播 / N 人看过」→ 下播时循环响铃 + 振动 + 全屏闹钟。

> 旧版（App 内嵌 H5 直播间 + JS 检测）已废弃：网页版直播间会引导下载 App、且没有登录态，实际跑不通。

## 与安卓 1.2.0 的对应关系

| 安卓 1.2.0 | iOS 2.0 | 说明 |
|---|---|---|
| MediaProjection 屏幕共享 | ReplayKit 屏幕广播扩展 | iOS 必须由用户在系统弹窗/控制中心手动开启，每次都要 |
| PaddleOCR + ONNX（16MB 模型） | 系统 Vision 文字识别 | 不用带模型，内存占用小 |
| 下播提示正则、`N 人看过`、`N 人想看` | **逐字一致**（`Shared/DetectionEngine.swift`） | 直接复用安卓验证过的规则 |
| 至少 N 次 + 下播确认时间 | 连续 N 次（默认 2）+ 确认时间（默认 2 秒） | 先看到过「直播中」才允许触发下播 |
| 悬浮窗（检测次数/状态） | ❌ iOS 不允许跨 App 悬浮窗 | 改为 App 首页状态卡 + 本地通知 |
| 通知栏常驻 + 停止按钮 | 本地通知 + App 内「停止盯播」（通过 Darwin 通知结束广播） | |
| 开播提醒 / 下播提醒 / 循环响铃（闹钟音量）/ 振动 | 全部支持；响铃用手机媒体音量（iOS 不能改音量） | |
| 截图自检（只测 OCR） | 「自检」页：相册选图 → 抓文字 → 给出判定 | 不保存截图、不触发响铃 |
| 分享链接 / 打开本机 App / 直播间管理 | 不需要（直接读屏，任意 App 任意直播间） | |

## 架构

```
DingBo.app
 ├── Shared/                       （App 与扩展共用）
 │   ├── DetectionEngine.swift    匹配正则 + 状态机（直播中 → 复核中 → 已下播）
 │   ├── OcrEngine.swift          Vision 文字识别
 │   └── DarwinBus.swift          Darwin 通知总线（事件带 base64 JSON，不依赖 App Group）
 └── PlugIns/DingBoBroadcast.appex
     └── BroadcastSampleHandler.swift  RPBroadcastSampleHandler：约 0.85s 一帧 → 缩到 1280 → OCR → 状态机 → 发事件

宿主 App 收到事件后：更新状态/日志、开播提醒、下播时 ringing+vibrate+本地通知+全屏闹钟。
切到直播 App 后靠循环播放静音 wav（mixWithOthers）保活，不然 App 被挂起就收不到事件、也响不了铃。
```

## 关键文件

- `ios/project.yml`：两个 target（`DingBo` + `DingBoBroadcast`），扩展通过 `embed: true` 嵌入，`UIBackgroundModes: audio`
- `ios/DingBoBroadcast/Info.plist`：`com.apple.broadcast-services-upload`，`RPBroadcastProcessModeSampleBuffer`
- `ios/DingBo/Resources/alarm.wav`、`silence.wav`：脚本生成的提示音与静音保活音频
- `ios/DingBo/Views/HomeView.swift`：状态卡 + 开始/停止 + 3 步引导 + 最近信号
- `ios/DingBo/Views/SelfTestView.swift`：截图自检 + 提醒测试
- `ios/DingBo/Views/SettingsView.swift`：确认次数/确认时间/开播提醒/铃声/振动/全屏闹钟/保持亮屏
- `ios/DingBo/Views/AlarmView.swift`：全屏下播闹钟

## 已知限制（iOS 系统约束）

1. 每次盯播都要手动开启屏幕广播（控制中心或 App 内「开始屏幕识别」弹窗）；锁屏/停止录屏后检测结束。
2. 无跨 App 悬浮窗；状态只能在 App 内和通知里看。
3. 响铃音量 = 媒体音量，静音键不影响（AVAudioSession `.playback`）。
4. 自签（免费 Apple ID）7 天过期，重新签名安装即可，数据保留。

## 云端打包

推送 `main` 即触发 `.github/workflows/build-ipa.yml`（macos-15 + Xcode 26，无签名编译 → 打包 IPA → 上传 artifact）。
下载后在 Windows 用 Sideloadly + 自己的 Apple ID 签名安装，步骤见根目录 `打包IPA清单.md`。
