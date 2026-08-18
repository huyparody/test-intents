import AppIntents
import Foundation

/// The structured, system-visible representation of a product.
/// Siri, Shortcuts and Spotlight all resolve products through this entity.
struct ProductEntity: AppEntity, Identifiable, Hashable {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(
        name: "Product",
        numericFormat: "\(placeholder: .int) products"
    )

    static let defaultQuery = ProductEntityQuery()

    var id: String

    @Property(title: "Name")
    var name: String

    @Property(title: "Brand")
    var brand: String

    @Property(title: "Category")
    var category: String

    @Property(title: "Price")
    var price: Double

    @Property(title: "In stock")
    var inStock: Bool

    var symbol: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(name)",
            subtitle: "\(brand) · \(price.formatted(.currency(code: "GBP")))",
            image: .init(systemName: symbol)
        )
    }

    init(product: Product) {
        self.id = product.id
        self.symbol = product.symbol
        self.name = product.name
        self.brand = product.brand
        self.category = product.category
        self.price = product.price
        self.inStock = product.inStock
    }

    /// The underlying model, looked up fresh from the data source.
    @MainActor
    var product: Product? {
        get async { await IntentEnvironment.shop.product(id: id) }
    }

    static func == (lhs: ProductEntity, rhs: ProductEntity) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// Resolves products by identifier (Shortcuts) and by free text (Siri).
struct ProductEntityQuery: EntityStringQuery {

    @MainActor
    func entities(for identifiers: [ProductEntity.ID]) async throws -> [ProductEntity] {
        var found: [ProductEntity] = []
        for id in identifiers {
            if let product = await IntentEnvironment.shop.product(id: id) {
                found.append(ProductEntity(product: product))
            }
        }
        return found
    }

    /// Powers "save the Nike trainers for later" — Siri hands us the spoken
    /// text and we match it against the catalogue.
    @MainActor
    func entities(matching string: String) async throws -> [ProductEntity] {
        await IntentEnvironment.shop.search(string).map(ProductEntity.init(product:))
    }

    @MainActor
    func suggestedEntities() async throws -> [ProductEntity] {
        await IntentEnvironment.shop.products.prefix(8).map(ProductEntity.init(product:))
    }
}

/// A saved-for-later item, so Shortcuts can enumerate the saved list.
struct SavedItemEntity: AppEntity, Identifiable {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(
        name: "Saved Item",
        numericFormat: "\(placeholder: .int) saved items"
    )

    static let defaultQuery = SavedItemQuery()

    var id: String
    var name: String
    var brand: String
    var price: Double
    var symbol: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(name)",
            subtitle: "Saved · \(price.formatted(.currency(code: "GBP")))",
            image: .init(systemName: symbol)
        )
    }

    init(product: Product) {
        self.id = product.id
        self.name = product.name
        self.brand = product.brand
        self.price = product.price
        self.symbol = product.symbol
    }
}

struct SavedItemQuery: EntityQuery {
    @MainActor
    func entities(for identifiers: [SavedItemEntity.ID]) async throws -> [SavedItemEntity] {
        var found: [SavedItemEntity] = []
        for id in identifiers where await IntentEnvironment.shop.isSaved(id) {
            if let product = await IntentEnvironment.shop.product(id: id) {
                found.append(SavedItemEntity(product: product))
            }
        }
        return found
    }

    @MainActor
    func suggestedEntities() async throws -> [SavedItemEntity] {
        await IntentEnvironment.shop.savedProducts.map(SavedItemEntity.init(product:))
    }
}

/// Used by the conversational intent to branch on what the user wants to do.
enum ShoppingAction: String, AppEnum {
    case addToBasket
    case saveForLater

    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Shopping Action")

    static let caseDisplayRepresentations: [ShoppingAction: DisplayRepresentation] = [
        .addToBasket: DisplayRepresentation(title: "Add to basket", image: .init(systemName: "basket.fill")),
        .saveForLater: DisplayRepresentation(title: "Save for later", image: .init(systemName: "heart.fill"))
    ]
}
