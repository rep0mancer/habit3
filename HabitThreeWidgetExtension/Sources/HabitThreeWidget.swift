import SwiftUI
import SwiftData
import WidgetKit
import HabitCore

private struct HabitWidgetSnapshot: Identifiable {
    let id: UUID
    let name: String
    let colorHex: String
    let isCompletedToday: Bool

    init(id: UUID, name: String, colorHex: String, isCompletedToday: Bool) {
        self.id = id
        self.name = name
        self.colorHex = colorHex
        self.isCompletedToday = isCompletedToday
    }

    init(habit: Habit, targetDate: Date) {
        let isCompletedForTargetDate = habit.completionDates.contains {
            Calendar.current.isDate($0, inSameDayAs: targetDate)
        }

        self.id = habit.id
        self.name = habit.name
        self.colorHex = habit.colorHex
        self.isCompletedToday = isCompletedForTargetDate
    }
}

private struct HabitWidgetEntry: TimelineEntry {
    let date: Date
    let habits: [HabitWidgetSnapshot]
}

private struct HabitTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> HabitWidgetEntry {
        HabitWidgetEntry(
            date: .now,
            habits: [
                HabitWidgetSnapshot(id: UUID(), name: "Hydrate", colorHex: "#38BDF8", isCompletedToday: false),
                HabitWidgetSnapshot(id: UUID(), name: "Walk", colorHex: "#22C55E", isCompletedToday: true),
                HabitWidgetSnapshot(id: UUID(), name: "Read", colorHex: "#A78BFA", isCompletedToday: false)
            ]
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (HabitWidgetEntry) -> Void) {
        completion(HabitWidgetEntry(date: .now, habits: loadHabits(for: .now)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<HabitWidgetEntry>) -> Void) {
        let currentDate = Date()
        let calendar = Calendar.current

        let currentEntry = HabitWidgetEntry(date: currentDate, habits: loadHabits(for: currentDate))

        let startOfToday = calendar.startOfDay(for: currentDate)
        guard let midnightTomorrow = calendar.date(byAdding: .day, value: 1, to: startOfToday) else {
            completion(Timeline(entries: [currentEntry], policy: .atEnd))
            return
        }

        let midnightEntry = HabitWidgetEntry(date: midnightTomorrow, habits: loadHabits(for: midnightTomorrow))
        let timeline = Timeline(entries: [currentEntry, midnightEntry], policy: .after(midnightTomorrow))
        completion(timeline)
    }

    private func loadHabits(for targetDate: Date) -> [HabitWidgetSnapshot] {
        let context = ModelContext(HabitModelContainer.sharedPhoneContainer)
        var descriptor = FetchDescriptor<Habit>(sortBy: [SortDescriptor(\Habit.createdAt, order: .forward)])
        descriptor.fetchLimit = 6

        let habits = (try? context.fetch(descriptor)) ?? []

        return habits.map { HabitWidgetSnapshot(habit: $0, targetDate: targetDate) }
    }
}

struct HabitThreeWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: HabitIdentifiers.widgetKind, provider: HabitTimelineProvider()) { entry in
            HabitThreeWidgetView(entry: entry)
        }
        .configurationDisplayName("Habit Three")
        .description("Toggle habits directly from your Home Screen.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

private struct HabitThreeWidgetView: View {
    let entry: HabitWidgetEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Habit Three")
                    .font(.headline)
                Spacer()
                Text("Today")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if entry.habits.isEmpty {
                Text("Add habits in the app to see them here.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(entry.habits.prefix(3)) { habit in
                    HStack(spacing: 8) {
                        Circle()
                            .fill(Color(hex: habit.colorHex))
                            .frame(width: 8, height: 8)

                        Text(habit.name)
                            .font(.subheadline)
                            .lineLimit(1)

                        Spacer()

                        Button(intent: ToggleHabitIntent(habitId: habit.id.uuidString)) {
                            Image(systemName: habit.isCompletedToday ? "checkmark.circle.fill" : "circle")
                                .font(.body.bold())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .habitGlassCard(tint: Color(hex: "#38BDF8").opacity(0.25))
        .containerBackground(
            LinearGradient(
                colors: [Color(hex: "#0F172A"), Color(hex: "#1E293B")],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            for: .widget
        )
    }
}
