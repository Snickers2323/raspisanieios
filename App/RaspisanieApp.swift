import SwiftUI
import UserNotifications

@main
struct RaspisanieApp: App {
    @StateObject private var model = AppModel()
    @Environment(\.scenePhase) private var phase

    init() {
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
    }

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(model)
                .preferredColorScheme(.dark)
                .task {
                    _ = await Notifier.requestAuth()
                    await model.syncAll()
                }
        }
        .onChange(of: phase) { _, p in
            if p == .active {
                model.reload()
                Task { await model.syncAll() }
            }
            if p == .background {
                BGRefresh.schedule(data: model.data)
            }
        }
        .backgroundTask(.appRefresh(BGRefresh.id)) {
            await BGRefresh.handle()
        }
    }
}
