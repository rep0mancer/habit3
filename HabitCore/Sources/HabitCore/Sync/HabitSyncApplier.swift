import Foundation
import SwiftData

public enum HabitSyncApplier {
    public static func apply(_ payload: HabitSyncPayload, in container: ModelContainer) {
        let context = ModelContext(container)
        apply(payload, in: context)
    }

    public static func apply(_ payload: HabitSyncPayload, in context: ModelContext) {
        let targetId = payload.habitId
        let descriptor = FetchDescriptor<Habit>(predicate: #Predicate { habit in
            habit.id == targetId
        })

        let existingHabit = try? context.fetch(descriptor).first
        if let existingHabit, payload.timestamp < existingHabit.updatedAt { return }

        var shouldSave = false

        switch payload.action {
        case .create(let name, let colorHex):
            guard existingHabit == nil else { break }
            let habit = Habit(id: targetId, name: name, colorHex: colorHex)
            habit.createdAt = payload.timestamp
            habit.updatedAt = payload.timestamp
            context.insert(habit)
            shouldSave = true
        case .update(let name, let colorHex):
            guard let habit = existingHabit else { break }
            habit.name = name
            habit.colorHex = colorHex
            habit.updatedAt = payload.timestamp
            shouldSave = true
        case .toggle(let isCompleted, let completedAt):
            guard let habit = existingHabit else { break }
            habit.setCompleted(isCompleted, on: completedAt)
            habit.updatedAt = payload.timestamp
            shouldSave = true
        case .delete:
            guard let habit = existingHabit else { break }
            context.delete(habit)
            shouldSave = true
        }

        guard shouldSave else { return }

        do {
            try context.save()
        } catch {
            #if DEBUG
            print("Failed to save synced habit change: \(error.localizedDescription)")
            #endif
        }
    }
}
