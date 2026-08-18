import Foundation
import Observation

/// Single source of truth for the POC. Catalogue comes from bundled JSON;
/// the basket and the saved-for-later list persist in `UserDefaults` so that
/// App Intents launched in the background see the same state as the UI.
@MainActor
@Observable
final class ShopStore {
    static let shared = ShopStore()

    private(set) var products: [Product] = []
    private(set) var orders: [Order] = []
    private(set) var savedItemIDs: [String] = []
    private(set) var basket: [BasketLine] = []

    private let defaults = UserDefaults.standard
    private let savedKey = "very.savedForLater"
    private let basketKey = "very.basket"

    private init() {
        products = Self.load([Product].self, from: "products")
        orders = Self.load([Order].self, from: "orders").sorted { $0.placedAt > $1.placedAt }
        savedItemIDs = decode([String].self, key: savedKey) ?? []
        basket = decode([BasketLine].self, key: basketKey) ?? []
    }

    // MARK: - Catalogue

    func product(id: String) -> Product? {
        products.first { $0.id == id }
    }

    func order(id: String) -> Order? {
        orders.first { $0.id == id }
    }

    /// Token search shared by the search screen, the `ProductEntity` query and
    /// the conversational intent.
    ///
    /// Two rules matter for voice: every token must match (otherwise "air fryer"
    /// also returns AirPods and Air Max 90), and tokens match on word
    /// boundaries rather than raw substrings (otherwise "air" matches the
    /// middle of unrelated words).
    func search(_ term: String) -> [Product] {
        let query = term.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return products }

        let tokens = query.split(separator: " ").map(String.init)

        return products
            .compactMap { product -> (Product, Int)? in
                let words = product.searchWords
                // AND across tokens: a product must satisfy all of them.
                guard tokens.allSatisfy({ token in words.contains { $0.hasPrefix(token) } }) else {
                    return nil
                }

                var score = tokens.count
                let name = product.name.lowercased()
                if name.contains(query) { score += 5 }
                if name.hasPrefix(query) { score += 10 }
                return (product, score)
            }
            .sorted { $0.1 == $1.1 ? $0.0.rating > $1.0.rating : $0.1 > $1.1 }
            .map(\.0)
    }

    // MARK: - Save for later

    var savedProducts: [Product] {
        savedItemIDs.compactMap(product(id:))
    }

    func isSaved(_ productID: String) -> Bool {
        savedItemIDs.contains(productID)
    }

    @discardableResult
    func saveForLater(_ productID: String) -> Bool {
        guard product(id: productID) != nil, !isSaved(productID) else { return false }
        savedItemIDs.insert(productID, at: 0)
        persistSaved()
        return true
    }

    @discardableResult
    func removeFromSaved(_ productID: String) -> Bool {
        guard let index = savedItemIDs.firstIndex(of: productID) else { return false }
        savedItemIDs.remove(at: index)
        persistSaved()
        return true
    }

    func toggleSaved(_ productID: String) {
        if isSaved(productID) {
            removeFromSaved(productID)
        } else {
            saveForLater(productID)
        }
    }

    // MARK: - Basket

    var basketProducts: [(product: Product, quantity: Int)] {
        basket.compactMap { line in
            product(id: line.productID).map { ($0, line.quantity) }
        }
    }

    var basketItemCount: Int {
        basket.reduce(0) { $0 + $1.quantity }
    }

    var basketTotal: Double {
        basketProducts.reduce(0) { $0 + $1.product.price * Double($1.quantity) }
    }

    var formattedBasketTotal: String {
        basketTotal.formatted(.currency(code: "GBP"))
    }

    func quantityInBasket(_ productID: String) -> Int {
        basket.first { $0.productID == productID }?.quantity ?? 0
    }

    /// Adds to the basket and returns the resulting quantity for that line.
    @discardableResult
    func addToBasket(_ productID: String, quantity: Int = 1) -> Int {
        guard product(id: productID) != nil, quantity > 0 else { return 0 }
        if let index = basket.firstIndex(where: { $0.productID == productID }) {
            basket[index].quantity += quantity
        } else {
            basket.append(BasketLine(productID: productID, quantity: quantity))
        }
        persistBasket()
        return quantityInBasket(productID)
    }

    @discardableResult
    func removeFromBasket(_ productID: String) -> Bool {
        guard let index = basket.firstIndex(where: { $0.productID == productID }) else { return false }
        basket.remove(at: index)
        persistBasket()
        return true
    }

    func setQuantity(_ quantity: Int, for productID: String) {
        guard let index = basket.firstIndex(where: { $0.productID == productID }) else { return }
        if quantity <= 0 {
            basket.remove(at: index)
        } else {
            basket[index].quantity = quantity
        }
        persistBasket()
    }

    func emptyBasket() {
        basket.removeAll()
        persistBasket()
    }

    /// "Move to basket" from the saved list — the classic retail flow.
    @discardableResult
    func moveSavedToBasket(_ productID: String, quantity: Int = 1) -> Bool {
        guard isSaved(productID) else { return false }
        addToBasket(productID, quantity: quantity)
        removeFromSaved(productID)
        return true
    }

    // MARK: - Persistence

    private func persistSaved() {
        encode(savedItemIDs, key: savedKey)
    }

    private func persistBasket() {
        encode(basket, key: basketKey)
    }

    private func encode<T: Encodable>(_ value: T, key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        defaults.set(data, forKey: key)
    }

    private func decode<T: Decodable>(_ type: T.Type, key: String) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    private static func load<T: Decodable>(_ type: T.Type, from resource: String) -> T {
        guard let url = Bundle.main.url(forResource: resource, withExtension: "json"),
              let data = try? Data(contentsOf: url) else {
            fatalError("Missing bundled resource \(resource).json")
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        do {
            return try decoder.decode(type, from: data)
        } catch {
            fatalError("Could not decode \(resource).json: \(error)")
        }
    }
}
