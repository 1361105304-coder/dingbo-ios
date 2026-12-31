import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        ZStack {
            Color.appBG.ignoresSafeArea()

            TabView(selection: $store.selectedTab) {
                HomeView()
                    .tabItem { Label("监控", systemImage: "eye") }
                    .tag(AppTab.home)

                AccountsView()
                    .tabItem { Label("账号", systemImage: "person.crop.circle") }
                    .tag(AppTab.accounts)

                SettingsView()
                    .tabItem { Label("设置", systemImage: "slider.horizontal.3") }
                    .tag(AppTab.settings)
            }
            .tint(.ink)

            // 下播闹钟（全屏覆盖）
            if store.alarmVisible, let room = store.alarmRoom {
                AlarmView(room: room)
                    .transition(.opacity.combined(with: .scale(scale: 1.03)))
                    .zIndex(10)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: store.alarmVisible)
    }
}

#Preview {
    RootView()
        .environmentObject(AppStore())
}
