import SwiftUI
import HabitCore

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var storeManager: StoreManager

    @State private var isRestoring = false

    private let privacyPolicyURL = URL(string: "https://example.com/privacy")!
    private let termsOfServiceURL = URL(string: "https://example.com/terms")!

    var body: some View {
        NavigationStack {
            List {
                Section("Premium") {
                    HStack {
                        Text("Status")
                        Spacer()
                        Label(
                            storeManager.isPremium ? "Premium Active" : "Free Tier",
                            systemImage: storeManager.isPremium ? "checkmark.seal.fill" : "lock.open"
                        )
                        .foregroundStyle(storeManager.isPremium ? Color.green : .secondary)
                    }

                    Button {
                        Task {
                            isRestoring = true
                            await storeManager.restorePurchases()
                            isRestoring = false
                        }
                    } label: {
                        HStack {
                            Text("Restore Purchases")
                            Spacer()
                            if isRestoring {
                                ProgressView()
                            }
                        }
                    }
                    .disabled(isRestoring)
                }

                Section("Legal") {
                    Link("Privacy Policy", destination: privacyPolicyURL)
                    Link("Terms of Service", destination: termsOfServiceURL)
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}
