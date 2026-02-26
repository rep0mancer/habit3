import SwiftUI
import SwiftData
import WidgetKit
import HabitCore

private struct WatchHabitSnapshot: Identifiable {
    let id: UUID
    let name: String
    let isCompleted: Bool
}

private struct HabitThreeWatchWidgetEntry: TimelineEntry {
    let date: Date
    let completedCount: Int
    let totalCount: Int
    let habits: [WatchHabitSnapshot]
}

private struct HabitThreeWatchTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> HabitThreeWatchWidgetEntry {
        HabitThreeWatchWidgetEntry(
            date: .now,
            completedCount: 2,
            totalCount: 3,
            habits: [
                WatchHabitSnapshot(id: UUID(), name: "Hydrate", isCompleted: true),
                WatchHabitSnapshot(id: UUID(), name: "Walk", isCompleted: true),
                WatchHabitSnapshot(id: UUID(), name: "Read", isCompleted: false)
            ]
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (HabitThreeWatchWidgetEntry) -> Void) {
        completion(loadEntry(for: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<HabitThreeWatchWidgetEntry>) -> Void) {
        let currentDate = Date()
        let calendar = Calendar.current

        let currentEntry = loadEntry(for: currentDate)
        let startOfToday = calendar.startOfDay(for: currentDate)

        guard let midnightTomorrow = calendar.date(byAdding: .day, value: 1, to: startOfToday) else {
            completion(Timeline(entries: [currentEntry], policy: .atEnd))
            return
        }

        let midnightEntry = loadEntry(for: midnightTomorrow)
        completion(Timeline(entries: [currentEntry, midnightEntry], policy: .after(midnightTomorrow)))
    }

    private func loadEntry(for targetDate: Date) -> HabitThreeWatchWidgetEntry {
        let context = ModelContext(HabitModelContainer.watchContainer)
        var descriptor = FetchDescriptor<Habit>(sortBy: [SortDescriptor(\Habit.createdAt, order: .forward)])
        descriptor.fetchLimit = 8

        let habits = (try? context.fetch(descriptor)) ?? []
        let snapshots = habits.map { habit in
            let completed = habit.completionDates.contains { date in
                Calendar.current.isDate(date, inSameDayAs: targetDate)
            }

            return WatchHabitSnapshot(id: habit.id, name: habit.name, isCompleted: completed)
        }

        return HabitThreeWatchWidgetEntry(
            date: targetDate,
            completedCount: snapshots.filter(\.isCompleted).count,
            totalCount: snapshots.count,
            habits: snapshots
        )
    }
}

struct HabitThreeWatchWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: HabitIdentifiers.watchWidgetKind, provider: HabitThreeWatchTimelineProvider()) { entry in
            HabitThreeWatchWidgetView(entry: entry)
        }
        .configurationDisplayName("Habit Progress")
        .description("Quick view of daily habit completion on Apple Watch.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular])
    }
}

private struct HabitThreeWatchWidgetView: View {
    @Environment(\.widgetFamily) private var family

    let entry: HabitThreeWatchWidgetEntry

    private var goalCount: Int {
        max(entry.totalCount, 1)
    }

    private var firstPendingName: String? {
        entry.habits.first(where: { !$0.isCompleted })?.name
    }

    var body: some View {
        switch family {
        case .accessoryCircular:
            Gauge(value: Double(entry.completedCount), in: 0 ... Double(goalCount)) {
                EmptyView()
            } currentValueLabel: {
                Text("\(entry.completedCount)")
                    .font(.caption2.bold())
            }
            .gaugeStyle(.accessoryCircularCapacity)

        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text("Habits")
                    .font(.caption2)
                    .fontWeight(.semibold)

                Text("\(entry.completedCount)/\(entry.totalCount) complete")
                    .font(.caption)

                if let firstPendingName {
                    Text(firstPendingName)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

        default:
            Text("\(entry.completedCount)/\(entry.totalCount)")
        }
    }
}
