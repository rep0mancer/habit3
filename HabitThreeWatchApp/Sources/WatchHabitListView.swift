import SwiftUI
import SwiftData
import HabitCore

struct WatchHabitListView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var storeManager: StoreManager

    @Query(sort: [SortDescriptor(\Habit.createdAt, order: .forward)]) private var habits: [Habit]

    @State private var showingAddHabit = false
    @State private var showingEditHabit = false
    @State private var newHabitName = ""
    @State private var selectedHex = "#22C55E"
    @State private var editingHabitId: UUID?
    @State private var editingHabitName = ""
    @State private var editingHex = "#22C55E"

    private var canAddHabit: Bool {
        HabitFreemiumGate.canAddHabit(currentCount: habits.count, isPremium: storeManager.isPremium)
    }

    private let colors = ["#22C55E", "#38BDF8", "#F97316", "#EAB308", "#A78BFA", "#F43F5E"]

    var body: some View {
        List {
            ForEach(habits) { habit in
                Button {
                    toggle(habit)
                } label: {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(Color(hex: habit.colorHex))
                            .frame(width: 8, height: 8)

                        Text(habit.name)
                            .lineLimit(1)

                        Spacer(minLength: 8)

                        Image(systemName: habit.isCompletedToday ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(habit.isCompletedToday ? .green : .secondary)
                    }
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button {
                        beginEditing(habit)
                    } label: {
                        Label("Edit", systemImage: "pencil")
                    }

                    Button(role: .destructive) {
                        deleteHabit(habit)
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                }
            }

            if canAddHabit {
                Button("Add Habit") {
                    showingAddHabit = true
                }
            } else if !storeManager.isPremium {
                Section {
                    Text("Free tier is limited to 3 habits.")
                        .font(.footnote)

                    Button("Upgrade $4.99") {
                        Task {
                            _ = try? await storeManager.purchasePremium()
                        }
                    }
                }
            }
        }
        .sheet(isPresented: $showingAddHabit) {
            addHabitSheet
        }
        .sheet(isPresented: $showingEditHabit) {
            editHabitSheet
        }
        .navigationTitle("Habits")
    }

    private var addHabitSheet: some View {
        VStack(spacing: 10) {
            TextField("Habit Name", text: $newHabitName)

            HStack(spacing: 8) {
                ForEach(colors, id: \.self) { hex in
                    Button {
                        selectedHex = hex
                    } label: {
                        Circle()
                            .fill(Color(hex: hex))
                            .frame(width: 18, height: 18)
                            .overlay(
                                Circle()
                                    .stroke(.white.opacity(selectedHex == hex ? 1 : 0.25), lineWidth: 1.5)
                            )
                    }
                }
            }

            Button("Save") {
                addHabit()
            }
            .disabled(newHabitName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding()
    }

    private var editHabitSheet: some View {
        VStack(spacing: 10) {
            TextField("Habit Name", text: $editingHabitName)

            HStack(spacing: 8) {
                ForEach(colors, id: \.self) { hex in
                    Button {
                        editingHex = hex
                    } label: {
                        Circle()
                            .fill(Color(hex: hex))
                            .frame(width: 18, height: 18)
                            .overlay(
                                Circle()
                                    .stroke(.white.opacity(editingHex == hex ? 1 : 0.25), lineWidth: 1.5)
                            )
                    }
                }
            }

            Button("Save") {
                saveEditedHabit()
            }
            .disabled(editingHabitName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding()
    }

    private func toggle(_ habit: Habit) {
        let actionTime = Date.now
        let completed = habit.toggle(on: actionTime)

        do {
            try modelContext.save()
            WatchSyncManager.shared.sendAction(
                .toggle(isCompleted: completed, completedAt: actionTime),
                for: habit.id,
                timestamp: actionTime
            )
        } catch {
            // no-op on watch UI; next sync/app launch will reconcile
        }
    }

    private func addHabit() {
        let trimmed = newHabitName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard canAddHabit else { return }

        let actionTime = Date.now
        let newHabit = Habit(name: trimmed, colorHex: selectedHex)
        newHabit.createdAt = actionTime
        newHabit.updatedAt = actionTime
        modelContext.insert(newHabit)

        do {
            try modelContext.save()
            WatchSyncManager.shared.sendAction(
                .create(name: newHabit.name, colorHex: newHabit.colorHex),
                for: newHabit.id,
                timestamp: actionTime
            )
        } catch {
            return
        }

        newHabitName = ""
        selectedHex = colors.first ?? "#22C55E"
        showingAddHabit = false
    }

    private func beginEditing(_ habit: Habit) {
        editingHabitId = habit.id
        editingHabitName = habit.name
        editingHex = habit.colorHex
        showingEditHabit = true
    }

    private func saveEditedHabit() {
        guard let targetId = editingHabitId else { return }
        let trimmed = editingHabitName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard let habit = habits.first(where: { $0.id == targetId }) else { return }

        let actionTime = Date.now
        habit.name = trimmed
        habit.colorHex = editingHex
        habit.updatedAt = actionTime

        guard (try? modelContext.save()) != nil else { return }

        WatchSyncManager.shared.sendAction(
            .update(name: habit.name, colorHex: habit.colorHex),
            for: habit.id,
            timestamp: actionTime
        )

        editingHabitId = nil
        editingHabitName = ""
        editingHex = colors.first ?? "#22C55E"
        showingEditHabit = false
    }

    private func deleteHabit(_ habit: Habit) {
        let actionTime = Date.now
        let targetId = habit.id
        modelContext.delete(habit)

        guard (try? modelContext.save()) != nil else { return }
        WatchSyncManager.shared.sendAction(.delete, for: targetId, timestamp: actionTime)
    }
}
