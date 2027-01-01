import SwiftUI
import UIKit
import UserNotifications
import AVFoundation

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate, ObservableObject {
    @Published var alarm: AlarmMoment?
    private var player: AVAudioPlayer?
    private var timeout: DispatchWorkItem?

    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler reply: @escaping (UNNotificationPresentationOptions) -> Void) {
        if notification.request.identifier == NoticeID.end {
            DispatchQueue.main.async { self.present(at: notification.date) }
            reply([])
        } else { reply([.banner, .list]) }
    }
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler reply: @escaping () -> Void) {
        let event = response.notification
        let show = event.request.identifier == NoticeID.end && response.actionIdentifier == UNNotificationDefaultActionIdentifier
        DispatchQueue.main.async {
            if show { self.present(at: event.date) }
            reply()
        }
    }
    func present(at date: Date = Date(), preview: Bool = false) {
        dismiss()
        alarm = AlarmMoment(date: date, preview: preview)
        resumeTone()
        let stop = DispatchWorkItem { [weak self] in self?.dismiss() }
        timeout = stop
        DispatchQueue.main.asyncAfter(deadline: .now() + (preview ? 60 : 300), execute: stop)
    }
    func resumeTone() {
        guard alarm != nil, player == nil, let file = Bundle.main.url(forResource: "DingBo", withExtension: "wav") else { return }
        do {
            let audio = AVAudioSession.sharedInstance()
            try audio.setCategory(.playback, mode: .default)
            try audio.setActive(true)
            let tone = try AVAudioPlayer(contentsOf: file)
            tone.numberOfLoops = -1
            tone.prepareToPlay()
            if tone.play() { player = tone }
        } catch {
            // The swipe screen remains available even without an audio route.
        }
    }
    func pauseTone() {
        if player != nil {
            player?.stop()
            player = nil
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }
    func dismiss() {
        timeout?.cancel()
        timeout = nil
        alarm = nil
        pauseTone()
    }
}
struct AlarmMoment: Identifiable {
    let id = UUID()
    let date: Date
    let preview: Bool
}
@main
struct DingBoApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    var body: some Scene {
        WindowGroup { HostView(delegate: delegate) }
    }
}

struct HostView: View {
    @ObservedObject var delegate: AppDelegate
    @Environment(\.scenePhase) private var phase
    var body: some View {
        Home(testAlarm: { delegate.present(preview: true) })
            .fullScreenCover(item: $delegate.alarm) { item in
                AlarmFace(moment: item, end: { delegate.dismiss() })
                    .interactiveDismissDisabled()
            }
            .onChange(of: phase) { _, next in
                if next == .background { delegate.pauseTone() }
                if next == .active { delegate.resumeTone() }
            }
    }
}
