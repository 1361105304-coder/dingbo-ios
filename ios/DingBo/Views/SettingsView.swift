import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: AppStore

    private let secondOptions: [Double] = [1, 2, 3, 5, 10]

    var body: some View {
        VStack(spacing: 0) {
            LargeHeader(eyebrow: "提醒与检测", title: "设置")
            Form {
                Section {
                    Stepper(value: $store.settings.confirmCount, in: 1...5) {
                        HStack {
                            Text("至少连续识别")
                            Spacer()
                            Text("\(store.settings.confirmCount) 次")
                                .foregroundStyle(.secondary)
                        }
                    }
                    Picker("下播确认时间", selection: $store.settings.confirmSeconds) {
                        ForEach(secondOptions, id: \.self) { value in
                            Text(value == floor(value) ? "\(Int(value)) 秒" : "\(value) 秒")
                                .tag(value)
                        }
                    }
                } header: {
                    Text("下播确认（防误报）")
                } footer: {
                    Text("先看到过「直播中」，之后连续 \(store.settings.confirmCount) 次且持续满 \(Int(store.settings.confirmSeconds)) 秒都读到下播提示，才会响铃。中途读到直播信号会清零复核。")
                }

                Section {
                    Toggle("开播提醒", isOn: $store.settings.notifyLive)
                    Toggle("循环响铃", isOn: $store.settings.ringEnabled)
                    Toggle("振动", isOn: $store.settings.vibrateEnabled)
                    Toggle("全屏闹钟", isOn: $store.settings.fullScreenAlarm)
                    Toggle("盯播时保持亮屏", isOn: $store.settings.keepScreenOn)
                } header: {
                    Text("提醒")
                } footer: {
                    Text("响铃跟随手机媒体音量（iOS 不允许 App 改音量），静音键不影响播放，建议把音量调大；振动按系统设置生效。")
                }

                Section {
                    Button {
                        store.testRingtone()
                    } label: {
                        Label("测试铃声和振动", systemImage: "speaker.wave.2.fill")
                    }
                    Button {
                        store.simulateEndAlarm()
                    } label: {
                        Label("模拟下播提醒", systemImage: "bell.fill")
                    }
                    Button(role: .destructive) {
                        store.resetSettings()
                    } label: {
                        Label("恢复默认设置", systemImage: "arrow.counterclockwise")
                    }
                } header: {
                    Text("测试")
                }

                Section {
                    infoLine("版本", "盯播 \(AppConfig.appVersion) · 屏幕识别版")
                    infoLine("识别方式", "屏幕帧 → 本机 OCR → 规则匹配")
                    infoLine("隐私", "不联网、不录音、不保存或上传画面")
                    infoLine("已知限制", "每次需手动开启屏幕直播；锁屏后会停止；无悬浮窗")
                } header: {
                    Text("关于")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.appBG)
        }
        .background(Color.appBG)
    }

    private func infoLine(_ title: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(title)
                .foregroundStyle(.secondary)
            Spacer(minLength: 16)
            Text(value)
                .multilineTextAlignment(.trailing)
                .foregroundStyle(Color.ink)
        }
        .font(.system(size: 13))
    }
}

#Preview {
    SettingsView()
        .environmentObject(AppStore())
}
