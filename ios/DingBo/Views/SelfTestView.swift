import SwiftUI
import PhotosUI
import UIKit

struct SelfTestView: View {
    @EnvironmentObject private var store: AppStore

    @State private var pickerItem: PhotosPickerItem?
    @State private var preview: UIImage?
    @State private var lines: [String] = []
    @State private var verdictText: String?
    @State private var verdictColor: Color = .ink2
    @State private var analyzing = false
    @State private var errorText: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                LargeHeader(eyebrow: "只在本机识别 · 不保存截图", title: "自检")
                screenshotCard
                ringCard
                limitsCard
            }
            .padding(.bottom, 28)
        }
        .background(Color.appBG)
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task { await analyze(item) }
        }
    }

    // MARK: - 截图自检

    private var screenshotCard: some View {
        Card {
            Text("截图自检")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Color.ink)
                .padding(.bottom, 6)

            Text("选一张包含下播提示（例如“直播已结束”）的原始竖屏截图，测试本机文字识别能不能认出来。仅测试文字识别，不保存截图、不触发响铃。")
                .font(.system(size: 12))
                .foregroundStyle(Color.ink2)
                .padding(.bottom, 12)

            PhotosPicker(selection: $pickerItem, matching: .images, photoLibrary: .shared()) {
                HStack(spacing: 6) {
                    Image(systemName: "photo.on.rectangle")
                        .font(.system(size: 14, weight: .bold))
                    Text(preview == nil ? "选择截图" : "换一张")
                        .font(.system(size: 14, weight: .bold))
                }
                .foregroundStyle(Color.ink)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.ink.opacity(0.05))
                )
            }
            .buttonStyle(.plain)

            if analyzing {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("正在本机识别…")
                        .font(.system(size: 12))
                        .foregroundStyle(Color.ink2)
                }
                .padding(.top, 12)
            }

            if let errorText {
                Text(errorText)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.liveRed)
                    .padding(.top, 10)
            }

            if let preview {
                Image(uiImage: preview)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 220)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .frame(maxWidth: .infinity)
                    .padding(.top, 12)
            }

            if let verdictText {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 13, weight: .bold))
                    Text(verdictText)
                        .font(.system(size: 13, weight: .bold))
                }
                .foregroundStyle(verdictColor)
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(verdictColor.opacity(0.10))
                )
                .padding(.top, 12)
            }

            if !lines.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    Text("识别到 \(lines.count) 行文字")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Color.ink3)
                        .padding(.bottom, 2)
                    ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                        Text(line)
                            .font(.system(size: 12))
                            .foregroundStyle(Color.ink)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(Color.ink.opacity(0.035))
                )
                .padding(.top, 10)
            }
        }
        .padding(.horizontal, 16)
    }

    @MainActor
    private func analyze(_ item: PhotosPickerItem) async {
        analyzing = true
        errorText = nil
        verdictText = nil
        lines = []
        preview = nil

        do {
            guard let data = try await item.loadTransferable(type: Data.self),
                  let image = UIImage(data: data) else {
                errorText = "无法读取这张图"
                analyzing = false
                return
            }
            preview = image
            guard let cg = image.cgImage else {
                errorText = "无法读取这张图"
                analyzing = false
                return
            }
            let recognized = await Task.detached(priority: .userInitiated) {
                OcrEngine.recognize(cgImage: cg)
            }.value
            lines = recognized
            apply(verdictFor(recognized))
        } catch {
            errorText = "无法读取这张图"
        }
        analyzing = false
    }

    private func verdictFor(_ recognized: [String]) -> (String, Color) {
        if recognized.isEmpty {
            return ("没有读到清晰文字", .ink2)
        }
        let result = DetectionRules.classify(recognized)
        switch result.signal {
        case .ended:
            return ("命中下播提示：\(result.matched ?? "")", .liveRed)
        case .live:
            return ("检测到直播信号：\(result.matched ?? "")", .okGreen)
        case .notLive:
            return ("看到“人想看”（未开播页面）：\(result.matched ?? "")", .amber)
        case .unclear:
            return ("有文字，但未命中下播/直播提示", .ink2)
        }
    }

    @MainActor
    private func apply(_ verdict: (String, Color)) {
        verdictText = verdict.0
        verdictColor = verdict.1
    }

    // MARK: - 提醒测试

    private var ringCard: some View {
        Card {
            Text("提醒测试")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Color.ink)
                .padding(.bottom, 6)

            Text("只测试声音和振动，不读取屏幕。响铃约 3.5 秒后自动停；模拟下播会弹出全屏闹钟，需要手动点停。")
                .font(.system(size: 12))
                .foregroundStyle(Color.ink2)
                .padding(.bottom, 12)

            HStack(spacing: 10) {
                SecondaryButton(title: "测试铃声和振动", systemImage: "speaker.wave.2.fill") {
                    store.testRingtone()
                }
                SecondaryButton(title: "模拟下播提醒", systemImage: "bell.fill", tint: .liveRed) {
                    store.simulateEndAlarm()
                }
            }
        }
        .padding(.horizontal, 16)
    }

    // MARK: - 限制说明

    private var limitsCard: some View {
        Card {
            Text("iOS 版与安卓版的差别")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Color.ink)
                .padding(.bottom, 8)

            limitRow("悬浮窗", "iOS 不允许在其他 App 上叠加悬浮窗，检测次数和状态在本 App 与通知里查看。")
            limitRow("启动方式", "每次都要在系统弹窗/控制中心手动开启屏幕直播（系统限制）。")
            limitRow("覆盖平台", "读的是屏幕画面，抖音、快手、小红书、淘宝、天猫、视频号等都能识别。")
            limitRow("隐私", "不录音、不保存或上传画面，识别只在本机完成；不用时请从控制中心停止。")
        }
        .padding(.horizontal, 16)
    }

    private func limitRow(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Color.ink)
            Text(detail)
                .font(.system(size: 12))
                .foregroundStyle(Color.ink2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 5)
    }
}

#Preview {
    SelfTestView()
        .environmentObject(AppStore())
}
