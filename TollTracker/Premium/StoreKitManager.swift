import StoreKit
import Foundation

@MainActor
final class StoreKitManager: ObservableObject {
    static let shared = StoreKitManager()

    @Published var products: [Product] = []
    @Published var purchasedProductIDs = Set<String>()
    @Published var isPremium = false

    private let monthlyProductID = "com.tollme.tolltracker.premium.monthly"
    private let yearlyProductID = "com.tollme.tolltracker.premium.yearly"
    private var updateListenerTask: Task<Void, Error>?

    private init() {
        updateListenerTask = listenForTransactions()
        Task { await loadProducts() }
        Task { await updatePurchaseStatus() }
    }

    deinit {
        updateListenerTask?.cancel()
    }

    var monthlyProduct: Product? {
        products.first { $0.id == monthlyProductID }
    }

    var yearlyProduct: Product? {
        products.first { $0.id == yearlyProductID }
    }

    func loadProducts() async {
        do {
            products = try await Product.products(for: [monthlyProductID, yearlyProductID])
        } catch {
            print("Failed to load products: \(error.localizedDescription)")
        }
    }

    func purchase(_ product: Product) async throws -> Transaction? {
        let result = try await product.purchase()

        switch result {
        case .success(let verification):
            let transaction = try checkVerified(verification)
            await updatePurchaseStatus()
            await transaction.finish()
            return transaction

        case .userCancelled:
            return nil

        case .pending:
            return nil

        @unknown default:
            return nil
        }
    }

    func restorePurchases() async {
        try? await AppStore.sync()
        await updatePurchaseStatus()
    }

    private func updatePurchaseStatus() async {
        var purchased = Set<String>()

        for await result in Transaction.currentEntitlements {
            if let transaction = try? checkVerified(result) {
                purchased.insert(transaction.productID)
            }
        }

        purchasedProductIDs = purchased
        isPremium = purchased.contains(monthlyProductID) || purchased.contains(yearlyProductID)
    }

    private func listenForTransactions() -> Task<Void, Error> {
        Task.detached { @MainActor [weak self] in
            for await result in Transaction.updates {
                if let transaction = try? self?.checkVerified(result) {
                    self?.objectWillChange.send()
                    await self?.updatePurchaseStatus()
                    await transaction.finish()
                }
            }
        }
    }

    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified:
            throw StoreError.failedVerification
        case .verified(let safe):
            return safe
        }
    }

    enum StoreError: Error {
        case failedVerification
    }
}
