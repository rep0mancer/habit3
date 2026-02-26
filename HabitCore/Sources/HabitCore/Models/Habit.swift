import Foundation
import SwiftData

@Model
public final class Habit {
    public var id: UUID
    public var name: String
    public var colorHex: String
    public var completionDates: [Date]
    public var createdAt: Date
    public var updatedAt: Date

    public var isCompletedToday: Bool {
        completionDates.contains { Calendar.current.isDateInToday($0) }
    }

    public init(id: UUID = UUID(), name: String, colorHex: String = "#FFFFFF") {
        self.id = id
        self.name = name
        self.colorHex = colorHex
        self.completionDates = []
        self.createdAt = .now
        self.updatedAt = .now
    }
}

public extension Habit {
    func isCompleted(on date: Date = .now, calendar: Calendar = .current) -> Bool {
        completionDates.contains { calendar.isDate($0, inSameDayAs: date) }
    }

    @discardableResult
    func toggle(on date: Date = .now, calendar: Calendar = .current) -> Bool {
        let newValue = !isCompleted(on: date, calendar: calendar)
        setCompleted(newValue, on: date, calendar: calendar)
        return newValue
    }

    func setCompleted(_ completed: Bool, on date: Date = .now, calendar: Calendar = .current) {
        completionDates.removeAll { calendar.isDate($0, inSameDayAs: date) }
        if completed {
            completionDates.append(calendar.startOfDay(for: date))
        }

        updatedAt = date
    }
}
