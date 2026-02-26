import Foundation
import StoreKit

public enum StoreError: Error {
    case failedVerification
    case missingProduct
}

@MainActor
public final class StoreManager: ObservableObject {
    @Published public private(set) var products: [Product] = []
    @Published public private(set) var isPremium = false

    private var updatesTask: Task<Void, Never>?

    public init() {}

    deinit {
        updatesTask?.cancel()
    }

    public func bootstrap() async {
        await loadProducts()
        await refreshEntitlements()
    }

    public func startObservingTransactions() {
        updatesTask?.cancel()
        updatesTask = Task {
            for await _ in Transaction.updates {
                await self.refreshEntitlements()
            }
        }
    }

    public func loadProducts() async {
        do {
            products = try await Product.products(for: [HabitIdentifiers.premiumEntitlementID])
        } catch {
            products = []
        }
    }

    public func refreshEntitlements() async {
        var hasPremium = false

        for await entitlement in Transaction.currentEntitlements {
            guard case .verified(let transaction) = entitlement else { continue }
            guard transaction.productID == HabitIdentifiers.premiumEntitlementID else { continue }
            guard transaction.revocationDate == nil else { continue }

            hasPremium = true
            break
        }

        isPremium = hasPremium
    }

    public func restorePurchases() async {
        try? await AppStore.sync()
        await refreshEntitlements()
    }

    @discardableResult
    public func purchasePremium() async throws -> Bool {
        if products.isEmpty {
            await loadProducts()
        }

        guard let product = products.first(where: { $0.id == HabitIdentifiers.premiumEntitlementID }) else {
            throw StoreError.missingProduct
        }

        let purchaseResult = try await product.purchase()

        switch purchaseResult {
        case .success(let verificationResult):
            let transaction = try verified(verificationResult)
            await transaction.finish()
            await refreshEntitlements()
            return true
        case .pending, .userCancelled:
            return false
        @unknown default:
            return false
        }
    }

    private func verified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .verified(let safeValue):
            return safeValue
        case .unverified:
            throw StoreError.failedVerification
        }
    }
}
