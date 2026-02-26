import Foundation

public struct HabitSyncPayload: Sendable {
    public enum Action: Sendable {
        case create(name: String, colorHex: String)
        case update(name: String, colorHex: String)
        case toggle(isCompleted: Bool, completedAt: Date)
        case delete
    }

    public let habitId: UUID
    public let action: Action
    public let timestamp: Date

    public init(habitId: UUID, action: Action, timestamp: Date = .now) {
        self.habitId = habitId
        self.action = action
        self.timestamp = timestamp
    }

    public init?(dictionary: [String: Any]) {
        guard let rawID = dictionary[Keys.id] as? String,
              let habitID = UUID(uuidString: rawID) else {
            return nil
        }

        let payloadTimestampInterval = dictionary[Keys.timestamp] as? TimeInterval
        let payloadTimestamp = payloadTimestampInterval.map(Date.init(timeIntervalSince1970:)) ?? .now

        let action: Action

        if let rawAction = dictionary[Keys.action] as? String,
           let actionType = ActionType(rawValue: rawAction) {
            switch actionType {
            case .create:
                guard let name = dictionary[Keys.name] as? String,
                      let colorHex = dictionary[Keys.colorHex] as? String else {
                    return nil
                }
                action = .create(name: name, colorHex: colorHex)
            case .update:
                guard let name = dictionary[Keys.name] as? String,
                      let colorHex = dictionary[Keys.colorHex] as? String else {
                    return nil
                }
                action = .update(name: name, colorHex: colorHex)
            case .toggle:
                guard let isCompleted = dictionary[Keys.isCompleted] as? Bool else {
                    return nil
                }
                let timestamp = dictionary[Keys.completedAt] as? TimeInterval
                let completedAt = timestamp.map(Date.init(timeIntervalSince1970:)) ?? .now
                action = .toggle(isCompleted: isCompleted, completedAt: completedAt)
            case .delete:
                action = .delete
            }
        } else if let isCompleted = dictionary[Keys.isCompleted] as? Bool {
            // Backward compatibility for old toggle-only payloads.
            let timestamp = dictionary[Keys.completedAt] as? TimeInterval
            let completedAt = timestamp.map(Date.init(timeIntervalSince1970:)) ?? .now
            action = .toggle(isCompleted: isCompleted, completedAt: completedAt)
        } else {
            return nil
        }

        self.habitId = habitID
        self.action = action
        self.timestamp = payloadTimestamp
    }

    public var dictionary: [String: Any] {
        var payload: [String: Any] = [
            Keys.id: habitId.uuidString,
            Keys.timestamp: timestamp.timeIntervalSince1970
        ]

        switch action {
        case .create(let name, let colorHex):
            payload[Keys.action] = ActionType.create.rawValue
            payload[Keys.name] = name
            payload[Keys.colorHex] = colorHex
        case .update(let name, let colorHex):
            payload[Keys.action] = ActionType.update.rawValue
            payload[Keys.name] = name
            payload[Keys.colorHex] = colorHex
        case .toggle(let isCompleted, let completedAt):
            payload[Keys.action] = ActionType.toggle.rawValue
            payload[Keys.isCompleted] = isCompleted
            payload[Keys.completedAt] = completedAt.timeIntervalSince1970
        case .delete:
            payload[Keys.action] = ActionType.delete.rawValue
        }

        return payload
    }
}

private enum Keys {
    static let id = "id"
    static let timestamp = "timestamp"
    static let action = "action"
    static let name = "name"
    static let colorHex = "colorHex"
    static let isCompleted = "isCompleted"
    static let completedAt = "completedAt"
}

private enum ActionType: String {
    case create
    case update
    case toggle
    case delete
}
