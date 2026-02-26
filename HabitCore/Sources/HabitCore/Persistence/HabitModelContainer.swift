import Foundation
import SwiftData

public enum HabitStorageContext {
    case phoneAndWidget
    case watchOnly
    case inMemoryPreview
}

public enum HabitModelContainer {
    public static let schema = Schema([Habit.self])

    public static let sharedPhoneContainer = makeContainer(for: .phoneAndWidget)
    public static let watchContainer = makeContainer(for: .watchOnly)

    public static func makeContainer(for context: HabitStorageContext) -> ModelContainer {
        let configuration: ModelConfiguration

        switch context {
        case .phoneAndWidget:
            configuration = ModelConfiguration(
                schema: schema,
                groupContainer: .identifier(HabitIdentifiers.appGroupIdentifier),
                cloudKitDatabase: .automatic
            )
        case .watchOnly:
            configuration = ModelConfiguration(
                schema: schema,
                cloudKitDatabase: .automatic
            )
        case .inMemoryPreview:
            configuration = ModelConfiguration(
                schema: schema,
                isStoredInMemoryOnly: true
            )
        }

        do {
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Failed to create Habit ModelContainer: \(error)")
        }
    }
}
