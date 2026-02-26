import Foundation

public enum HabitLimitError: LocalizedError {
    case freeTierLimitReached(limit: Int)

    public var errorDescription: String? {
        switch self {
        case .freeTierLimitReached(let limit):
            return "Free tier is limited to \(limit) habits. Upgrade once to add unlimited habits."
        }
    }
}

public enum HabitFreemiumGate {
    public static let freeTierLimit = 3

    public static func canAddHabit(currentCount: Int, isPremium: Bool) -> Bool {
        isPremium || currentCount < freeTierLimit
    }

    public static func validateCanInsert(currentCount: Int, isPremium: Bool) throws {
        guard canAddHabit(currentCount: currentCount, isPremium: isPremium) else {
            throw HabitLimitError.freeTierLimitReached(limit: freeTierLimit)
        }
    }
}
