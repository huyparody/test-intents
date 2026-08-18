import AppIntents
import SwiftUI

enum OrderIntentError: Swift.Error, CustomLocalizedStringResourceConvertible {
    case noOrders
    case notFound(String)

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .noOrders: "You don't have any orders on Very yet."
        case .notFound(let reference): "I couldn't find order \(reference)."
        }
    }
}

/// "Hey Siri, track my order on Very"
///
/// Multi-turn: with one order in flight Siri answers straight away; with
/// several, it asks which one before reading the status back.
struct TrackOrderIntent: AppIntent {
    static let title: LocalizedStringResource = "Track an order"
    static let description = IntentDescription(
        "Reads back the delivery status of one of your orders.",
        categoryName: "Orders",
        searchKeywords: ["track", "order", "delivery", "parcel", "where is"]
    )

    static let openAppWhenRun = false

    @Parameter(title: "Order", description: "Leave empty to track your latest order.")
    var order: OrderEntity?

    static var parameterSummary: some ParameterSummary {
        Summary("Track \(\.$order)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        let orders = await IntentEnvironment.shop.orders
        guard !orders.isEmpty else { throw OrderIntentError.noOrders }

        let resolved = try await resolveOrder(among: orders)
        guard let model = await resolved.order else {
            throw OrderIntentError.notFound(resolved.reference)
        }

        let itemNames = model.items.map(\.name).joined(separator: ", ")
        let dialog: IntentDialog = "Your order \(model.reference) \(model.trackingSummary). It contains \(itemNames)."

        return .result(dialog: dialog) {
            OrderSnippetView(order: model)
        }
    }

    /// The conversational bit: use what the user said, otherwise fall back to
    /// the single order in flight, otherwise ask.
    @MainActor
    private func resolveOrder(among orders: [Order]) async throws -> OrderEntity {
        if let order { return order }

        let inFlight = orders.filter { !$0.isDelivered }
        if inFlight.count == 1 {
            return OrderEntity(order: inFlight[0])
        }
        if orders.count == 1 {
            return OrderEntity(order: orders[0])
        }

        let candidates = (inFlight.isEmpty ? orders : inFlight).map(OrderEntity.init(order:))
        if candidates.count == 1 { return candidates[0] }

        return try await $order.requestDisambiguation(
            among: candidates,
            dialog: "You have \(candidates.count) orders. Which one would you like to track?"
        )
    }
}

/// "Hey Siri, show my orders on Very"
struct ShowOrdersIntent: AppIntent {
    static let title: LocalizedStringResource = "Show orders"
    static let description = IntentDescription(
        "Opens your order history.",
        categoryName: "Orders",
        searchKeywords: ["orders", "purchases", "history", "deliveries"]
    )

    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        let orders = await IntentEnvironment.shop.orders
        guard !orders.isEmpty else { throw OrderIntentError.noOrders }

        IntentEnvironment.router.showOrders()

        let inFlight = orders.filter { !$0.isDelivered }.count
        let dialog: IntentDialog = inFlight > 0
            ? "You have \(orders.count) orders, \(inFlight) still on the way."
            : "You have \(orders.count) orders, all delivered."

        return .result(dialog: dialog) {
            OrderListSnippetView(orders: orders)
        }
    }
}

/// "Hey Siri, buy my last order again on Very" — refills the basket from a
/// previous order, with a confirmation turn because it changes the basket.
struct ReorderIntent: AppIntent {
    static let title: LocalizedStringResource = "Buy an order again"
    static let description = IntentDescription(
        "Adds everything from a previous order back into your basket.",
        categoryName: "Orders",
        searchKeywords: ["reorder", "buy again", "repeat order"]
    )

    @Parameter(title: "Order", description: "Leave empty to repeat your most recent order.")
    var order: OrderEntity?

    static var parameterSummary: some ParameterSummary {
        Summary("Buy \(\.$order) again")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        let store = IntentEnvironment.shop
        guard let latest = await store.orders.first else { throw OrderIntentError.noOrders }

        let target = order ?? OrderEntity(order: latest)
        guard let model = await target.order else {
            throw OrderIntentError.notFound(target.reference)
        }

        // Only items still in the catalogue and in stock can be re-added.
        var available: [(product: Product, quantity: Int)] = []
        for item in model.items {
            if let product = await store.product(id: item.productID), product.inStock {
                available.append((product, item.quantity))
            }
        }
        guard !available.isEmpty else {
            throw ShopIntentError.outOfStock(model.items.first?.name ?? model.reference)
        }

        let subtotal = available
            .reduce(0) { $0 + $1.product.price * Double($1.quantity) }
            .formatted(.currency(code: "GBP"))

        try await requestConfirmation(
            actionName: .add,
            dialog: "Add \(available.count) item\(available.count == 1 ? "" : "s") from order \(model.reference) to your basket for \(subtotal)?"
        )

        for line in available {
            await store.addToBasket(line.product.id, quantity: line.quantity)
        }

        let total = await store.formattedBasketTotal
        let lines = await store.basketProducts

        return .result(dialog: "Added them back to your basket. Your total is \(total).") {
            BasketSnippetView(lines: lines, total: total)
        }
    }
}
