import Foundation

// The ONLY two things the App Intents layer needs from the host app.
// Everything in `Intents/` talks to the app through these protocols — never to
// a concrete type — so dropping this folder into a different codebase means
// implementing two adapters, not editing thirteen intents.
//
// Both are deliberately `async`: a real app fetches from a repository, a
// database or the network. A synchronous implementation (like `ShopStore` in
// this POC) satisfies an `async` requirement without any changes.

/// Read and write access to catalogue, basket and saved-for-later.
@MainActor
protocol ShopIntentsDataSource {
    // Reads
    var products: [Product] { get async }
    var orders: [Order] { get async }
    var savedProducts: [Product] { get async }
    var basketProducts: [(product: Product, quantity: Int)] { get async }
    var basketItemCount: Int { get async }
    var formattedBasketTotal: String { get async }

    func product(id: String) async -> Product?
    func order(id: String) async -> Order?
    func search(_ term: String) async -> [Product]
    func isSaved(_ productID: String) async -> Bool

    // Writes
    @discardableResult func saveForLater(_ productID: String) async -> Bool
    @discardableResult func removeFromSaved(_ productID: String) async -> Bool
    @discardableResult func addToBasket(_ productID: String, quantity: Int) async -> Int
    @discardableResult func moveSavedToBasket(_ productID: String, quantity: Int) async -> Bool
}

/// Used only by intents with `openAppWhenRun = true`: put the app on the right
/// screen before `perform()` returns. Back this with whatever the host app
/// already has — a coordinator, a router, or a deep-link URL handler.
@MainActor
protocol ShopIntentsRouter {
    func showSavedItems()
    func showBasket()
    func showOrders()
    func showProduct(id: String)
    func showOrder(id: String)
    func showSearch(term: String)
}

/// Wiring point. The host app assigns its own adapters once, at launch.
/// Being `var` also makes the intents testable: swap in a fake, run
/// `perform()`, assert on the result.
///
/// This file deliberately references NO type from the host app, so it compiles
/// as-is the moment it lands in another project. Until `install(shop:router:)`
/// is called the placeholders below answer with empty data and trip an
/// assertion in debug builds — a loud signal in development, a quiet no-op in
/// production rather than a crash in front of the user.
@MainActor
enum IntentEnvironment {
    private(set) static var shop: any ShopIntentsDataSource = UnconfiguredShop()
    private(set) static var router: any ShopIntentsRouter = UnconfiguredRouter()

    /// Call once at launch, before any intent can run. The system may launch
    /// the app in the background purely to run an intent, so this belongs in
    /// `App.init()` or `didFinishLaunching` — never in a view's `.task`.
    static func install(shop: any ShopIntentsDataSource, router: any ShopIntentsRouter) {
        self.shop = shop
        self.router = router
    }

    /// Test seam: inject fakes, run `perform()`, assert on the result.
    static func installForTesting(shop: any ShopIntentsDataSource, router: any ShopIntentsRouter) {
        install(shop: shop, router: router)
    }
}

// MARK: - Placeholders used before wiring

private struct UnconfiguredShop: ShopIntentsDataSource {
    private func warn(_ member: String = #function) {
        assertionFailure("IntentEnvironment.install(shop:router:) was never called — \(member) has no data source.")
    }

    var products: [Product] { get async { warn(); return [] } }
    var orders: [Order] { get async { warn(); return [] } }
    var savedProducts: [Product] { get async { warn(); return [] } }
    var basketProducts: [(product: Product, quantity: Int)] { get async { warn(); return [] } }
    var basketItemCount: Int { get async { warn(); return 0 } }
    var formattedBasketTotal: String { get async { warn(); return "" } }

    func product(id: String) async -> Product? { warn(); return nil }
    func order(id: String) async -> Order? { warn(); return nil }
    func search(_ term: String) async -> [Product] { warn(); return [] }
    func isSaved(_ productID: String) async -> Bool { warn(); return false }

    func saveForLater(_ productID: String) async -> Bool { warn(); return false }
    func removeFromSaved(_ productID: String) async -> Bool { warn(); return false }
    func addToBasket(_ productID: String, quantity: Int) async -> Int { warn(); return 0 }
    func moveSavedToBasket(_ productID: String, quantity: Int) async -> Bool { warn(); return false }
}

private struct UnconfiguredRouter: ShopIntentsRouter {
    private func warn(_ member: String = #function) {
        assertionFailure("IntentEnvironment.install(shop:router:) was never called — \(member) has nowhere to navigate.")
    }

    func showSavedItems() { warn() }
    func showBasket() { warn() }
    func showOrders() { warn() }
    func showProduct(id: String) { warn() }
    func showOrder(id: String) { warn() }
    func showSearch(term: String) { warn() }
}
