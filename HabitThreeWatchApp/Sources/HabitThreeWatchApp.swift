import SwiftUI
import SwiftData
import HabitCore

@main
struct HabitThreeWatchApp: App {
    @StateObject private var storeManager = StoreManager()
    private let modelContainer = HabitModelContainer.watchContainer

    init() {
        let container = HabitModelContainer.watchContainer

        WatchSyncManager.shared.setReceiver { payload in
            HabitSyncApplier.apply(payload, in: container)
        }

        WatchSyncManager.shared.activate()
    }

    var body: some Scene {
        WindowGroup {
            WatchHabitListView()
                .environmentObject(storeManager)
                .task {
                    await storeManager.bootstrap()
                    storeManager.startObservingTransactions()
                }
        }
        .modelContainer(modelContainer)
    }
}
