import AppIntents
import SwiftUI

/// The multi-turn conversational flow.
///
/// "Hey Siri, shop on Very"
///   → Siri: "What are you looking for?"            (requestValue on searchTerm)
///   → user: "an air fryer"
///   → Siri: "I found 2. Which one?"                (requestDisambiguation on product)
///   → user: "the Ninja one"
///   → Siri: "Add to basket, or save for later?"    (requestDisambiguation on action)
///   → user: "add to basket"
///   → Siri: "How many?"                            (requestValue on quantity)
///   → user: "two"
///   → Siri: "Add 2 Ninja Air Fryer Max, £299.98?"  (requestConfirmation)
///   → user: "yes"  → done, with a snippet.
///
/// Every parameter is optional so nothing is auto-resolved before `perform()`
/// runs — that keeps the whole conversation explicit and readable.
struct ShoppingAssistantIntent: AppIntent {
    static let title: LocalizedStringResource = "Shop with Very"
    static let description = IntentDescription(
        "Find something, then add it to your basket or save it for later — all by voice.",
        categoryName: "Browse",
        searchKeywords: ["shop", "buy", "find", "assistant"]
    )

    static let openAppWhenRun = false

    @Parameter(title: "Search term")
    var searchTerm: String?

    @Parameter(title: "Product")
    var product: ProductEntity?

    @Parameter(title: "Action")
    var action: ShoppingAction?

    @Parameter(title: "Quantity", inclusiveRange: (1, 20))
    var quantity: Int?

    static var parameterSummary: some ParameterSummary {
        Summary("Shop for \(\.$searchTerm) on Very") {
            \.$product
            \.$action
            \.$quantity
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        let store = IntentEnvironment.shop

        // Turn 1 — what are we shopping for?
        let term = try await $searchTerm.requestValue(
            "What are you looking for on Very?"
        )

        let matches = await store.search(term)
        guard !matches.isEmpty else {
            throw ShopIntentError.noResults(term)
        }

        // Turn 2 — which product? Skipped automatically when there's only one.
        let chosen: ProductEntity
        if let product, await product.product != nil {
            chosen = product
        } else if matches.count == 1 {
            chosen = ProductEntity(product: matches[0])
        } else {
            chosen = try await $product.requestDisambiguation(
                among: matches.prefix(6).map(ProductEntity.init(product:)),
                dialog: "I found \(matches.count) results for \(term). Which one did you mean?"
            )
        }

        guard let model = await chosen.product else {
            throw ShopIntentError.noResults(term)
        }

        // Turn 3 — what should we do with it?
        let decision: ShoppingAction
        if let action {
            decision = action
        } else {
            decision = try await $action.requestDisambiguation(
                among: [.addToBasket, .saveForLater],
                dialog: "Would you like to add \(model.name) to your basket, or save it for later?"
            )
        }

        switch decision {
        case .saveForLater:
            guard !(await store.isSaved(model.id)) else {
                return .result(dialog: "\(model.name) is already saved for later.") {
                    ProductSnippetView(product: model, caption: "Already saved")
                }
            }
            await store.saveForLater(model.id)
            SpotlightIndexer.reindex(product: model)
            let saved = await store.savedProducts
            return .result(dialog: "Saved \(model.name) for later. You now have \(saved.count) saved items.") {
                ProductListSnippetView(title: "Saved for later", products: saved)
            }

        case .addToBasket:
            guard model.inStock else {
                throw ShopIntentError.outOfStock(model.name)
            }

            // Turn 4 — how many?
            let amount = try await $quantity.requestValue(
                "How many \(model.name) would you like?"
            )

            let lineTotal = (model.price * Double(amount)).formatted(.currency(code: "GBP"))

            // Turn 5 — confirm before we change the basket.
            try await requestConfirmation(
                actionName: .add,
                dialog: "Add \(amount) \(model.name) for \(lineTotal) to your basket?"
            )

            await store.addToBasket(model.id, quantity: amount)

            let count = await store.basketItemCount
            let total = await store.formattedBasketTotal
            let lines = await store.basketProducts

            return .result(
                dialog: "Done. Your basket now has \(count) item\(count == 1 ? "" : "s"), totalling \(total)."
            ) {
                BasketSnippetView(lines: lines, total: total)
            }
        }
    }
}
