import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        ZStack {
            Color.appBG.ignoresSafeArea()

            TabView(selection: $store.selectedTab) {
                HomeView()
                    .tabItem { Label("盯播", systemImage: "eye") }
                    .tag(AppTab.home)

                SelfTestView()
                    .tabItem { Label("自检", systemImage: "checkmark.seal") }
                    .tag(AppTab.test)

                SettingsView()
                    .tabItem { Label("设置", systemImage: "slider.horizontal.3") }
                    .tag(AppTab.settings)
            }
            .tint(.ink)

            if let banner = store.banner {
                VStack {
                    Text(banner)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(Color.ink.opacity(0.92)))
                        .padding(.top, 10)
                        .transition(.move(edge: .top).combined(with: .opacity))
                    Spacer()
                }
                .zIndex(20)
                .allowsHitTesting(false)
            }

            if store.alarmVisible {
                AlarmView()
                    .transition(.opacity)
                    .zIndex(30)
            }
        }
        .animation(.easeInOut(duration: 0.22), value: store.alarmVisible)
        .animation(.easeInOut(duration: 0.2), value: store.banner)
    }
}

#Preview {
    RootView()
        .environmentObject(AppStore())
}
