import Foundation

// REFERENCE ONLY — not wired up, but compiled so it can never go stale.
//
// This is what adopting the `Intents/` folder looks like in a codebase that
// shares nothing with this POC: different model names, an async throwing
// repository, a UIKit coordinator instead of a SwiftUI router.
//
// Nothing in `Intents/` changes. You write the two adapters below.

// MARK: - Pretend this is the host app's existing code

private struct CatalogueItem {
    let sku: String
    let title: String
    let vendor: String
    let department: String
    let priceMinorUnits: Int      // 14999 = £149.99
    let available: Bool
    let blurb: String
    let stars: Double
}

private struct WishlistEntry { let sku: String }

private actor CatalogueAPI {
    func fetchAll() async throws -> [CatalogueItem] { [] }
    func item(sku: String) async throws -> CatalogueItem? { nil }
    func query(_ text: String) async throws -> [CatalogueItem] { [] }
}

private actor BasketAPI {
    func lines() async throws -> [(sku: String, qty: Int)] { [] }
    func add(sku: String, qty: Int) async throws -> Int { qty }
    func wishlist() async throws -> [WishlistEntry] { [] }
    func addToWishlist(sku: String) async throws {}
    func removeFromWishlist(sku: String) async throws {}
}

@MainActor
private final class AppCoordinator {
    static let shared = AppCoordinator()
    func push(_ route: String) {}
}

// MARK: - Adapter 1: data source

/// Maps the host app's types onto the shapes `Intents/` expects.
///
/// Note how the intents never learn that fetching can fail: the adapter
/// swallows errors into empty results. Siri gets "I couldn't find anything"
/// instead of an opaque crash — decide this policy here, once, rather than in
/// thirteen intents.
@MainActor
private final class ExampleShopAdapter: ShopIntentsDataSource {
    private let catalogue = CatalogueAPI()
    private let basketAPI = BasketAPI()

    // Mapping lives in one place. If the backend renames a field, this is the
    // only line that changes.
    private func map(_ item: CatalogueItem) -> Product {
        Product(
            id: item.sku,                              // must be STABLE across launches
            name: item.title,
            brand: item.vendor,
            category: item.department,
            price: Double(item.priceMinorUnits) / 100,
            colour: "",
            symbol: "shippingbox.fill",
            summary: item.blurb,
            rating: item.stars,
            inStock: item.available,
            keywords: [item.vendor, item.department]
        )
    }

    var products: [Product] {
        get async { ((try? await catalogue.fetchAll()) ?? []).map(map) }
    }

    var orders: [Order] {
        get async { [] }        // nối vào OrderAPI của bạn
    }

    var savedProducts: [Product] {
        get async {
            let skus = ((try? await basketAPI.wishlist()) ?? []).map(\.sku)
            var result: [Product] = []
            for sku in skus {
                if let item = try? await catalogue.item(sku: sku) { result.append(map(item)) }
            }
            return result
        }
    }

    var basketProducts: [(product: Product, quantity: Int)] {
        get async {
            let lines = (try? await basketAPI.lines()) ?? []
            var result: [(Product, Int)] = []
            for line in lines {
                if let item = try? await catalogue.item(sku: line.sku) {
                    result.append((map(item), line.qty))
                }
            }
            return result
        }
    }

    var basketItemCount: Int {
        get async { await basketProducts.reduce(0) { $0 + $1.quantity } }
    }

    var formattedBasketTotal: String {
        get async {
            let total = await basketProducts.reduce(0) { $0 + $1.product.price * Double($1.quantity) }
            return total.formatted(.currency(code: "GBP"))
        }
    }

    func product(id: String) async -> Product? {
        guard let item = try? await catalogue.item(sku: id) else { return nil }
        return map(item)
    }

    func order(id: String) async -> Order? { nil }

    func search(_ term: String) async -> [Product] {
        ((try? await catalogue.query(term)) ?? []).map(map)
    }

    func isSaved(_ productID: String) async -> Bool {
        ((try? await basketAPI.wishlist()) ?? []).contains { $0.sku == productID }
    }

    @discardableResult
    func saveForLater(_ productID: String) async -> Bool {
        do { try await basketAPI.addToWishlist(sku: productID); return true }
        catch { return false }
    }

    @discardableResult
    func removeFromSaved(_ productID: String) async -> Bool {
        do { try await basketAPI.removeFromWishlist(sku: productID); return true }
        catch { return false }
    }

    @discardableResult
    func addToBasket(_ productID: String, quantity: Int) async -> Int {
        (try? await basketAPI.add(sku: productID, qty: quantity)) ?? 0
    }

    @discardableResult
    func moveSavedToBasket(_ productID: String, quantity: Int) async -> Bool {
        guard await addToBasket(productID, quantity: quantity) > 0 else { return false }
        return await removeFromSaved(productID)
    }
}

// MARK: - Adapter 2: router

/// Backed by deep links here, but a coordinator, an `NSNotification` or a
/// `NavigationPath` all work — the intents only require that the app ends up
/// on the right screen.
@MainActor
private struct ExampleRouter: ShopIntentsRouter {
    func showSavedItems() { AppCoordinator.shared.push("myapp://wishlist") }
    func showBasket() { AppCoordinator.shared.push("myapp://basket") }
    func showOrders() { AppCoordinator.shared.push("myapp://orders") }
    func showProduct(id: String) { AppCoordinator.shared.push("myapp://product/\(id)") }
    func showOrder(id: String) { AppCoordinator.shared.push("myapp://order/\(id)") }
    func showSearch(term: String) { AppCoordinator.shared.push("myapp://search?q=\(term)") }
}

// MARK: - Wiring

/// Call once at launch, before any intent can run — in `App.init`,
/// `application(_:didFinishLaunchingWithOptions:)`, or a scene delegate.
@MainActor
private func installExampleAdapters() {
    IntentEnvironment.install(shop: ExampleShopAdapter(), router: ExampleRouter())
}
