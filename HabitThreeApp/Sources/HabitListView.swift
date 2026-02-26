import SwiftUI
import SwiftData
import StoreKit
import WidgetKit
import HabitCore

struct HabitListView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var storeManager: StoreManager

    @Query(sort: [SortDescriptor(\Habit.createdAt, order: .forward)]) private var habits: [Habit]

    @State private var isPresentingAddHabit = false
    @State private var isPresentingSettings = false
    @State private var editingHabit: Habit?
    @State private var addHabitErrorMessage = ""
    @State private var purchaseErrorMessage = ""

    private var canAddHabit: Bool {
        HabitFreemiumGate.canAddHabit(currentCount: habits.count, isPremium: storeManager.isPremium)
    }

    private var isShowingPurchaseCTA: Bool {
        !storeManager.isPremium && habits.count >= HabitFreemiumGate.freeTierLimit
    }

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(
                    colors: [Color(hex: "#0F172A"), Color(hex: "#1E293B"), Color(hex: "#0B1120")],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        header

                        ForEach(habits) { habit in
                            HabitRowView(habit: habit) {
                                toggleHabit(habit)
                            } onEdit: {
                                editingHabit = habit
                            } onDelete: {
                                deleteHabit(habit)
                            }
                        }

                        if habits.isEmpty {
                            emptyState
                        }

                        if isShowingPurchaseCTA {
                            premiumCard
                        }
                    }
                    .padding(20)
                }
            }
            .navigationTitle("Habit Three")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        isPresentingSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                            .font(.headline)
                    }
                    .accessibilityLabel("Settings")
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isPresentingAddHabit = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.headline)
                    }
                    .disabled(!canAddHabit)
                    .accessibilityLabel("Add Habit")
                }
            }
            .sheet(isPresented: $isPresentingAddHabit) {
                AddHabitSheet(canSave: canAddHabit) { name, colorHex in
                    addHabit(name: name, colorHex: colorHex)
                }
                .presentationDetents([.medium])
            }
            .sheet(isPresented: $isPresentingSettings) {
                SettingsView()
                    .environmentObject(storeManager)
            }
            .sheet(item: $editingHabit) { habit in
                EditHabitSheet(initialName: habit.name, initialHex: habit.colorHex) { name, colorHex in
                    editHabit(habit, name: name, colorHex: colorHex)
                }
                .presentationDetents([.medium])
            }
            .alert("Unable to Add Habit", isPresented: Binding(get: {
                !addHabitErrorMessage.isEmpty
            }, set: { newValue in
                if !newValue { addHabitErrorMessage = "" }
            })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(addHabitErrorMessage)
            }
            .alert("Purchase Error", isPresented: Binding(get: {
                !purchaseErrorMessage.isEmpty
            }, set: { newValue in
                if !newValue { purchaseErrorMessage = "" }
            })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(purchaseErrorMessage)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Track three habits for free. Tap to complete. Widgets and watch sync instantly.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.8))

            HStack {
                Label("\(habits.count)/\(HabitFreemiumGate.freeTierLimit) Free Habits", systemImage: "lock.open")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.white.opacity(0.12), in: Capsule())
                    .foregroundStyle(.white)

                if storeManager.isPremium {
                    Label("Premium", systemImage: "sparkles")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color(hex: "#34D399").opacity(0.22), in: Capsule())
                        .foregroundStyle(.white)
                }
            }
        }
        .habitGlassCard(tint: .white.opacity(0.28))
    }

    private var premiumCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Unlock unlimited habits")
                .font(.headline)
                .foregroundStyle(.white)

            Text("One-time purchase: $4.99")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.78))

            Button {
                Task {
                    await purchasePremium()
                }
            } label: {
                Text("Upgrade")
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color(hex: "#22C55E"))
        }
        .habitGlassCard(tint: Color(hex: "#22C55E").opacity(0.35))
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("No habits yet")
                .font(.headline)
                .foregroundStyle(.white)

            Text("Create your first habit with the + button.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.75))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .habitGlassCard(tint: Color(hex: "#38BDF8").opacity(0.25))
    }

    private func toggleHabit(_ habit: Habit) {
        let actionTime = Date.now
        let isCompleted = habit.toggle(on: actionTime)

        do {
            try modelContext.save()
            WatchSyncManager.shared.sendAction(
                .toggle(isCompleted: isCompleted, completedAt: actionTime),
                for: habit.id,
                timestamp: actionTime
            )
            WidgetCenter.shared.reloadTimelines(ofKind: HabitIdentifiers.widgetKind)
        } catch {
            addHabitErrorMessage = "Unable to update this habit right now."
        }
    }

    private func addHabit(name: String, colorHex: String) {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            addHabitErrorMessage = "Habit name cannot be empty."
            return
        }

        do {
            try HabitFreemiumGate.validateCanInsert(currentCount: habits.count, isPremium: storeManager.isPremium)

            let actionTime = Date.now
            let newHabit = Habit(name: trimmedName, colorHex: colorHex)
            newHabit.createdAt = actionTime
            newHabit.updatedAt = actionTime
            modelContext.insert(newHabit)
            try modelContext.save()

            WatchSyncManager.shared.sendAction(
                .create(name: newHabit.name, colorHex: newHabit.colorHex),
                for: newHabit.id,
                timestamp: actionTime
            )
            WidgetCenter.shared.reloadTimelines(ofKind: HabitIdentifiers.widgetKind)
        } catch {
            addHabitErrorMessage = error.localizedDescription
        }
    }

    private func editHabit(_ habit: Habit, name: String, colorHex: String) {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            addHabitErrorMessage = "Habit name cannot be empty."
            return
        }

        let actionTime = Date.now
        habit.name = trimmedName
        habit.colorHex = colorHex
        habit.updatedAt = actionTime

        do {
            try modelContext.save()
            WatchSyncManager.shared.sendAction(
                .update(name: habit.name, colorHex: habit.colorHex),
                for: habit.id,
                timestamp: actionTime
            )
            WidgetCenter.shared.reloadTimelines(ofKind: HabitIdentifiers.widgetKind)
        } catch {
            addHabitErrorMessage = "Unable to update this habit right now."
        }
    }

    private func deleteHabit(_ habit: Habit) {
        let actionTime = Date.now
        let targetId = habit.id
        modelContext.delete(habit)

        do {
            try modelContext.save()
            WatchSyncManager.shared.sendAction(.delete, for: targetId, timestamp: actionTime)
            WidgetCenter.shared.reloadTimelines(ofKind: HabitIdentifiers.widgetKind)
        } catch {
            addHabitErrorMessage = "Unable to delete this habit right now."
        }
    }

    private func purchasePremium() async {
        do {
            _ = try await storeManager.purchasePremium()
        } catch {
            purchaseErrorMessage = "Could not complete purchase. Please try again."
        }
    }
}

private struct HabitRowView: View {
    let habit: Habit
    let toggle: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(Color(hex: habit.colorHex))
                .frame(width: 12, height: 12)

            VStack(alignment: .leading, spacing: 2) {
                Text(habit.name)
                    .font(.headline)
                    .foregroundStyle(.white)

                Text(habit.isCompletedToday ? "Completed today" : "Tap to complete")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.65))
            }

            Spacer()

            Button(action: toggle) {
                Image(systemName: habit.isCompletedToday ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(habit.isCompletedToday ? Color(hex: "#4ADE80") : .white.opacity(0.75))
            }
            .buttonStyle(.plain)
        }
        .habitGlassCard(tint: Color(hex: habit.colorHex).opacity(0.38))
        .contextMenu {
            Button(action: onEdit) {
                Label("Edit Habit", systemImage: "pencil")
            }
            Button(role: .destructive, action: onDelete) {
                Label("Delete Habit", systemImage: "trash")
            }
        }
    }
}

private struct AddHabitSheet: View {
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var selectedHex = "#38BDF8"

    let canSave: Bool
    let onSave: (String, String) -> Void

    private let palette = ["#38BDF8", "#22C55E", "#F97316", "#EAB308", "#A78BFA", "#F43F5E"]

    var body: some View {
        NavigationStack {
            Form {
                Section("Habit") {
                    TextField("Name", text: $name)
                }

                Section("Color") {
                    HStack(spacing: 12) {
                        ForEach(palette, id: \.self) { hex in
                            Button {
                                selectedHex = hex
                            } label: {
                                Circle()
                                    .fill(Color(hex: hex))
                                    .frame(width: 28, height: 28)
                                    .overlay(
                                        Circle()
                                            .stroke(.white.opacity(selectedHex == hex ? 0.9 : 0.25), lineWidth: 2)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if !canSave {
                    Section {
                        Text("Free tier is limited to three habits. Upgrade to add more.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("New Habit")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(name, selectedHex)
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !canSave)
                }
            }
        }
    }
}

private struct EditHabitSheet: View {
    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var selectedHex: String

    let onSave: (String, String) -> Void

    private let palette = ["#38BDF8", "#22C55E", "#F97316", "#EAB308", "#A78BFA", "#F43F5E"]

    init(initialName: String, initialHex: String, onSave: @escaping (String, String) -> Void) {
        _name = State(initialValue: initialName)
        _selectedHex = State(initialValue: initialHex)
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Habit") {
                    TextField("Name", text: $name)
                }

                Section("Color") {
                    HStack(spacing: 12) {
                        ForEach(palette, id: \.self) { hex in
                            Button {
                                selectedHex = hex
                            } label: {
                                Circle()
                                    .fill(Color(hex: hex))
                                    .frame(width: 28, height: 28)
                                    .overlay(
                                        Circle()
                                            .stroke(.white.opacity(selectedHex == hex ? 0.9 : 0.25), lineWidth: 2)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .navigationTitle("Edit Habit")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(name, selectedHex)
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
