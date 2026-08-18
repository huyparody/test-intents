import AppIntents
import SwiftUI

enum ShopIntentError: Swift.Error, CustomLocalizedStringResourceConvertible {
    case noResults(String)
    case notSaved(String)
    case outOfStock(String)

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .noResults(let term):
            "I couldn't find anything matching \(term) on Very."
        case .notSaved(let name):
            "\(name) isn't in your saved items."
        case .outOfStock(let name):
            "Sorry, \(name) is out of stock right now."
        }
    }
}

// MARK: - Navigation intents

/// "Hey Siri, show my saved items on Very"
struct ShowSavedItemsIntent: AppIntent {
    static let title: LocalizedStringResource = "Show saved items"
    static let description = IntentDescription(
        "Opens your saved for later list.",
        categoryName: "Saved for later",
        searchKeywords: ["saved", "wishlist", "save for later", "favourites"]
    )

    /// Bring the app to the foreground on the Saved tab.
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        let saved = await IntentEnvironment.shop.savedProducts
        IntentEnvironment.router.showSavedItems()

        let dialog: IntentDialog = saved.isEmpty
            ? "You haven't saved anything for later yet."
            : "You have \(saved.count) item\(saved.count == 1 ? "" : "s") saved for later."

        return .result(dialog: dialog) {
            ProductListSnippetView(title: "Saved for later", products: saved)
        }
    }
}

/// "Hey Siri, show my basket on Very"
struct ShowBasketIntent: AppIntent {
    static let title: LocalizedStringResource = "Show basket"
    static let description = IntentDescription(
        "Opens your basket and reads back the total.",
        categoryName: "Basket",
        searchKeywords: ["basket", "cart", "bag", "checkout"]
    )

    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        let store = IntentEnvironment.shop
        IntentEnvironment.router.showBasket()

        let count = await store.basketItemCount
        let total = await store.formattedBasketTotal
        let lines = await store.basketProducts

        let dialog: IntentDialog = count == 0
            ? "Your basket is empty."
            : "You have \(count) item\(count == 1 ? "" : "s") in your basket, totalling \(total)."

        return .result(dialog: dialog) {
            BasketSnippetView(lines: lines, total: total)
        }
    }
}

/// Used by Spotlight results and by Shortcuts to jump straight to a product.
struct OpenProductIntent: AppIntent {
    static let title: LocalizedStringResource = "Open product"
    static let description = IntentDescription("Opens a product page in Very.", categoryName: "Browse")
    static let openAppWhenRun = true

    @Parameter(title: "Product", requestValueDialog: "Which product would you like to open?")
    var product: ProductEntity

    static var parameterSummary: some ParameterSummary {
        Summary("Open \(\.$product)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        guard let model = await product.product else {
            throw ShopIntentError.noResults(product.name)
        }
        IntentEnvironment.router.showProduct(id: model.id)

        let availability = model.inStock ? "It's in stock." : "It's out of stock right now."
        return .result(dialog: "\(model.name) by \(model.brand) is \(model.formattedPrice). \(availability)") {
            ProductSnippetView(product: model, caption: model.summary)
        }
    }
}

// MARK: - Save for later intents

/// "Hey Siri, save the Ninja air fryer for later on Very"
struct SaveForLaterIntent: AppIntent {
    static let title: LocalizedStringResource = "Save item for later"
    static let description = IntentDescription(
        "Adds a product to your saved for later list.",
        categoryName: "Saved for later",
        searchKeywords: ["save", "wishlist", "later"]
    )

    /// Runs in the background — Siri just confirms with a snippet.
    static let openAppWhenRun = false

    @Parameter(
        title: "Product",
        description: "The product to save.",
        requestValueDialog: "Which item would you like to save for later?"
    )
    var product: ProductEntity

    static var parameterSummary: some ParameterSummary {
        Summary("Save \(\.$product) for later")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        let store = IntentEnvironment.shop
        guard let model = await product.product else {
            throw ShopIntentError.noResults(product.name)
        }

        if await store.isSaved(model.id) {
            // Multi-turn: already saved, so offer the obvious next step.
            return .result(dialog: "\(model.name) is already in your saved items.") {
                ProductSnippetView(product: model, caption: "Already saved")
            }
        }

        await store.saveForLater(model.id)
        SpotlightIndexer.reindex(product: model)

        return .result(dialog: "Saved \(model.name) for later.") {
            ProductSnippetView(product: model, caption: "Saved for later")
        }
    }
}

struct RemoveFromSavedIntent: AppIntent {
    static let title: LocalizedStringResource = "Remove saved item"
    static let description = IntentDescription(
        "Removes a product from your saved for later list.",
        categoryName: "Saved for later"
    )

    @Parameter(title: "Item", requestValueDialog: "Which saved item should I remove?")
    var item: SavedItemEntity

    static var parameterSummary: some ParameterSummary {
        Summary("Remove \(\.$item) from saved items")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let store = IntentEnvironment.shop
        guard await store.isSaved(item.id) else {
            throw ShopIntentError.notSaved(item.name)
        }
        // Confirmation turn before a destructive change.
        try await requestConfirmation(
            actionName: .do,
            dialog: "Remove \(item.name) from your saved items?"
        )
        await store.removeFromSaved(item.id)
        return .result(dialog: "Removed \(item.name) from your saved items.")
    }
}

// MARK: - Basket intents

/// "Hey Siri, add the Nike trainers to my basket on Very"
/// Demonstrates a second follow-up turn: the quantity is asked for only when
/// the user didn't say it.
struct AddToBasketIntent: AppIntent {
    static let title: LocalizedStringResource = "Add to basket"
    static let description = IntentDescription(
        "Adds a product to your basket.",
        categoryName: "Basket",
        searchKeywords: ["basket", "cart", "buy", "add"]
    )

    @Parameter(title: "Product", requestValueDialog: "What would you like to add to your basket?")
    var product: ProductEntity

    @Parameter(title: "Quantity", description: "How many to add.", inclusiveRange: (1, 20))
    var quantity: Int?

    static var parameterSummary: some ParameterSummary {
        Summary("Add \(\.$product) to basket") {
            \.$quantity
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        let store = IntentEnvironment.shop
        guard let model = await product.product else {
            throw ShopIntentError.noResults(product.name)
        }
        guard model.inStock else {
            throw ShopIntentError.outOfStock(model.name)
        }

        // Follow-up turn — Siri asks, the user answers, then we continue.
        let amount = try await $quantity.requestValue(
            "How many \(model.name) would you like?"
        )

        let newQuantity = await store.addToBasket(model.id, quantity: amount)
        let total = await store.formattedBasketTotal

        return .result(
            dialog: "Added \(amount) \(model.name) to your basket. Your total is \(total)."
        ) {
            ProductSnippetView(product: model, caption: "Qty \(newQuantity) in your basket")
        }
    }
}

struct MoveSavedItemToBasketIntent: AppIntent {
    static let title: LocalizedStringResource = "Move saved item to basket"
    static let description = IntentDescription(
        "Moves an item from saved for later into your basket.",
        categoryName: "Basket"
    )

    @Parameter(title: "Item", requestValueDialog: "Which saved item should I move to your basket?")
    var item: SavedItemEntity

    static var parameterSummary: some ParameterSummary {
        Summary("Move \(\.$item) to basket")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        let store = IntentEnvironment.shop
        guard await store.moveSavedToBasket(item.id, quantity: 1),
              let model = await store.product(id: item.id) else {
            throw ShopIntentError.notSaved(item.name)
        }
        let total = await store.formattedBasketTotal
        let lines = await store.basketProducts
        return .result(dialog: "Moved \(model.name) into your basket.") {
            BasketSnippetView(lines: lines, total: total)
        }
    }
}

// MARK: - Search

/// "Hey Siri, search Very for an air fryer"
struct SearchProductsIntent: AppIntent {
    static let title: LocalizedStringResource = "Search products"
    static let description = IntentDescription(
        "Searches the Very catalogue.",
        categoryName: "Browse",
        searchKeywords: ["search", "find", "look for", "shop"]
    )

    @Parameter(title: "Search term", requestValueDialog: "What are you looking for?")
    var searchTerm: String

    @Parameter(title: "Open the app", default: false)
    var openApp: Bool

    static var parameterSummary: some ParameterSummary {
        Summary("Search Very for \(\.$searchTerm)") {
            \.$openApp
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView & ReturnsValue<[ProductEntity]> {
        let store = IntentEnvironment.shop
        let matches = await store.search(searchTerm)
        guard !matches.isEmpty else {
            // Don't dead-end the conversation: name a few departments instead.
            let departments = Set(await store.products.map(\.category)).sorted().prefix(3).joined(separator: ", ")
            return .result(
                value: [],
                dialog: "I couldn't find anything for \(searchTerm) on Very. You could try \(departments)."
            ) {
                ProductListSnippetView(title: "No results for “\(searchTerm)”", products: [])
            }
        }

        if openApp {
            IntentEnvironment.router.showSearch(term: searchTerm)
        }

        let dialog: IntentDialog = "I found \(matches.count) result\(matches.count == 1 ? "" : "s") for \(searchTerm). The top one is \(matches[0].name) at \(matches[0].formattedPrice)."

        return .result(
            value: matches.map(ProductEntity.init(product:)),
            dialog: dialog
        ) {
            ProductListSnippetView(title: "Results for “\(searchTerm)”", products: matches)
        }
    }
}

// MARK: - Browsing by category

/// Categories are a closed set, so they can be interpolated straight into a
/// Siri phrase: "Show trainers on Very", "Show televisions on Very".
enum ProductCategory: String, AppEnum, CaseIterable {
    case trainers = "Trainers"
    case hoodies = "Hoodies"
    case jeans = "Jeans"
    case coats = "Coats"
    case bags = "Bags"
    case televisions = "Televisions"
    case audio = "Audio"
    case wearables = "Wearables"
    case kitchen = "Kitchen"
    case home = "Home"
    case bedroom = "Bedroom"
    case toys = "Toys"

    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Category")

    static let caseDisplayRepresentations: [ProductCategory: DisplayRepresentation] = [
        .trainers: DisplayRepresentation(title: "Trainers", image: .init(systemName: "shoe.fill")),
        .hoodies: DisplayRepresentation(title: "Hoodies", image: .init(systemName: "tshirt.fill")),
        .jeans: DisplayRepresentation(title: "Jeans", image: .init(systemName: "figure.stand")),
        .coats: DisplayRepresentation(title: "Coats", image: .init(systemName: "jacket.fill")),
        .bags: DisplayRepresentation(title: "Bags", image: .init(systemName: "bag.fill")),
        .televisions: DisplayRepresentation(title: "Televisions", image: .init(systemName: "tv.fill")),
        .audio: DisplayRepresentation(title: "Audio", image: .init(systemName: "airpodspro")),
        .wearables: DisplayRepresentation(title: "Wearables", image: .init(systemName: "applewatch")),
        .kitchen: DisplayRepresentation(title: "Kitchen", image: .init(systemName: "frying.pan.fill")),
        .home: DisplayRepresentation(title: "Home", image: .init(systemName: "house.fill")),
        .bedroom: DisplayRepresentation(title: "Bedroom", image: .init(systemName: "bed.double.fill")),
        .toys: DisplayRepresentation(title: "Toys", image: .init(systemName: "teddybear.fill"))
    ]
}

/// "Hey Siri, show trainers on Very"
struct BrowseCategoryIntent: AppIntent {
    static let title: LocalizedStringResource = "Browse a category"
    static let description = IntentDescription(
        "Shows everything in one department.",
        categoryName: "Browse",
        searchKeywords: ["browse", "category", "department", "shop"]
    )

    @Parameter(title: "Category", requestValueDialog: "Which department would you like to browse?")
    var category: ProductCategory

    @Parameter(title: "Open the app", default: true)
    var openApp: Bool

    static var parameterSummary: some ParameterSummary {
        Summary("Browse \(\.$category) on Very") {
            \.$openApp
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView & ReturnsValue<[ProductEntity]> {
        let matches = await IntentEnvironment.shop.products.filter { $0.category == category.rawValue }
        guard !matches.isEmpty else {
            throw ShopIntentError.noResults(category.rawValue)
        }

        if openApp {
            IntentEnvironment.router.showSearch(term: category.rawValue)
        }

        let cheapest = matches.min { $0.price < $1.price }

        return .result(
            value: matches.map(ProductEntity.init(product:)),
            dialog: "There are \(matches.count) item\(matches.count == 1 ? "" : "s") in \(category.rawValue), starting at \(cheapest?.formattedPrice ?? "")."
        ) {
            ProductListSnippetView(title: category.rawValue, products: matches)
        }
    }
}
