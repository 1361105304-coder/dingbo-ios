import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showResetConfirm = false

    private let intervalOptions: [Double] = [2, 5, 10]
    private let confirmOptions: [Double] = [3, 5, 10]

    var body: some View {
        ZStack {
            Color.appBG.ignoresSafeArea()

            VStack(spacing: 0) {
                LargeHeader(eyebrow: "偏好", title: "设置")

                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        sectionLabel("下播提醒")

                        card {
                            toggleRow("铃声", subtitle: "下播后循环播放提醒铃声", isOn: $store.settings.ringEnabled)
                            divider
                            toggleRow("震动", subtitle: "响铃时同步持续震动", isOn: $store.settings.vibrateEnabled)
                            divider
                            toggleRow("全屏闹钟", subtitle: "下播时弹出全屏提醒，必须手动确认才停止", isOn: $store.settings.fullScreenAlarm)
                        }

                        sectionLabel("提醒铃声")

                        card {
                            ForEach(Ringtone.allCases) { tone in
                                Button {
                                    store.settings.ringtone = tone
                                } label: {
                                    ringRow(tone)
                                }
                                .buttonStyle(.plain)
                                if tone != Ringtone.allCases.last {
                                    divider
                                }
                            }
                        }

                        sectionLabel("检测")

                        card {
                            VStack(alignment: .leading, spacing: 9) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("检测频率")
                                        .font(.system(size: 14.5, weight: .semibold))
                                        .foregroundStyle(Color.ink)
                                    Text("页面停留前台时，多久读一次直播状态")
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(Color.ink2)
                                }
                                Picker("检测频率", selection: $store.settings.checkInterval) {
                                    ForEach(intervalOptions, id: \.self) { value in
                                        Text("\(Int(value)) 秒").tag(value)
                                    }
                                }
                                .pickerStyle(.segmented)
                                .labelsHidden()
                            }
                            .padding(14)

                            divider

                            VStack(alignment: .leading, spacing: 9) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("下播确认延迟")
                                        .font(.system(size: 14.5, weight: .semibold))
                                        .foregroundStyle(Color.ink)
                                    Text("首次看到“已结束”后再观察一段时间，避免误报")
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(Color.ink2)
                                }
                                Picker("下播确认延迟", selection: $store.settings.confirmDelay) {
                                    ForEach(confirmOptions, id: \.self) { value in
                                        Text("\(Int(value)) 秒").tag(value)
                                    }
                                }
                                .pickerStyle(.segmented)
                                .labelsHidden()
                            }
                            .padding(14)
                        }

                        sectionLabel("数据")

                        card {
                            Button {
                                store.clearEnded()
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("清空已下播的直播间")
                                            .font(.system(size: 14.5, weight: .semibold))
                                            .foregroundStyle(Color(red: 0.90, green: 0.28, blue: 0.30))
                                        Text("不影响正在盯或等待开播的直播间")
                                            .font(.system(size: 11.5))
                                            .foregroundStyle(Color.ink2)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(Color.ink3)
                                }
                                .padding(14)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            divider

                            Button {
                                showResetConfirm = true
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("恢复示例数据")
                                            .font(.system(size: 14.5, weight: .semibold))
                                            .foregroundStyle(Color.ink)
                                        Text("清空本地保存的直播间、登录态和设置")
                                            .font(.system(size: 11.5))
                                            .foregroundStyle(Color.ink2)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(Color.ink3)
                                }
                                .padding(14)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            divider

                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("版本")
                                        .font(.system(size: 14.5, weight: .semibold))
                                        .foregroundStyle(Color.ink)
                                    Text("盯播 1.0.0 · 自用版")
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(Color.ink2)
                                }
                                Spacer()
                                Text("2026.12")
                                    .font(.system(size: 12))
                                    .monospacedDigit()
                                    .foregroundStyle(Color.ink3)
                            }
                            .padding(14)
                        }

                        Text("检测逻辑只读取直播间页面公开显示的状态，不修改、不控制直播，不代替平台客户端的其他功能。")
                            .font(.system(size: 11.5))
                            .foregroundStyle(Color.ink3)
                            .lineSpacing(4)
                            .padding(.horizontal, 4)
                            .padding(.bottom, 10)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 24)
                }
            }
        }
        .confirmationDialog("恢复示例数据？", isPresented: $showResetConfirm, titleVisibility: .visible) {
            Button("清空并恢复", role: .destructive) {
                store.resetAllData()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("会清空本地保存的直播间、登录态和设置，恢复到两个示例直播间。")
        }
    }

    // MARK: - 组件
    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11.5, weight: .bold))
            .tracking(1)
            .foregroundStyle(Color.ink3)
            .padding(.horizontal, 4)
            .padding(.top, 6)
    }

    private func card<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) { content() }
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.card))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color.hairline, lineWidth: 1))
    }

    private var divider: some View {
        Rectangle().fill(Color.hairline).frame(height: 1)
    }

    private func toggleRow(_ title: String, subtitle: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundStyle(Color.ink)
                Text(subtitle)
                    .font(.system(size: 11.5))
                    .foregroundStyle(Color.ink2)
                    .lineSpacing(2)
            }
            Spacer(minLength: 8)
            Toggle("", isOn: isOn)
                .labelsHidden()
                .tint(.okGreen)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    private func ringRow(_ tone: Ringtone) -> some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Color(red: 0.953, green: 0.957, blue: 0.969))
                .frame(width: 34, height: 34)
                .overlay(
                    Image(systemName: tone.symbol)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.ink)
                )
            VStack(alignment: .leading, spacing: 2) {
                Text(tone.name)
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundStyle(Color.ink)
                Text(tone.detail)
                    .font(.system(size: 11.5))
                    .foregroundStyle(Color.ink2)
            }
            Spacer()
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 20))
                .foregroundStyle(store.settings.ringtone == tone ? Color.ink : Color(red: 0.81, green: 0.83, blue: 0.86))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .opacity(store.settings.ringtone == tone ? 1 : 0.92)
    }
}

#Preview {
    SettingsView()
        .environmentObject(AppStore())
}
