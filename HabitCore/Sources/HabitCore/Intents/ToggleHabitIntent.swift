#if os(iOS)
import AppIntents
import Foundation
import SwiftData
import WidgetKit

public struct ToggleHabitIntent: AppIntent {
    public static let title: LocalizedStringResource = "Toggle Habit"
    public static let description = IntentDescription("Toggle a habit directly from the widget and sync to iPhone and Apple Watch.")

    @Parameter(title: "Habit ID")
    public var habitId: String

    public init() {}

    public init(habitId: String) {
        self.habitId = habitId
    }

    public func perform() async throws -> some IntentResult {
        guard let id = UUID(uuidString: habitId) else { return .result() }
        let actionTime = Date.now

        let context = ModelContext(HabitModelContainer.sharedPhoneContainer)
        let descriptor = FetchDescriptor<Habit>(predicate: #Predicate { habit in
            habit.id == id
        })

        guard let habit = try context.fetch(descriptor).first else {
            return .result()
        }

        let isCompleted = habit.toggle(on: actionTime)
        try context.save()

        WatchSyncManager.shared.sendAction(
            .toggle(isCompleted: isCompleted, completedAt: actionTime),
            for: habit.id,
            timestamp: actionTime
        )
        WidgetCenter.shared.reloadTimelines(ofKind: HabitIdentifiers.widgetKind)

        return .result()
    }
}
#endif
