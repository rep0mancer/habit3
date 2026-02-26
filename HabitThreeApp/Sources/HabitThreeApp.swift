import SwiftUI
import SwiftData
import WidgetKit
import HabitCore

@main
struct HabitThreeApp: App {
    @StateObject private var storeManager = StoreManager()
    private let modelContainer = HabitModelContainer.sharedPhoneContainer

    init() {
        let container = HabitModelContainer.sharedPhoneContainer

        WatchSyncManager.shared.setReceiver { payload in
            HabitSyncApplier.apply(payload, in: container)
            await MainActor.run {
                WidgetCenter.shared.reloadTimelines(ofKind: HabitIdentifiers.widgetKind)
            }
        }

        WatchSyncManager.shared.activate()
    }

    var body: some Scene {
        WindowGroup {
            HabitListView()
                .environmentObject(storeManager)
                .task {
                    await storeManager.bootstrap()
                    storeManager.startObservingTransactions()
                }
        }
        .modelContainer(modelContainer)
    }
}
