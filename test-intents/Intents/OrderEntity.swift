import AppIntents
import Foundation

/// System-visible representation of an order, so Siri and Shortcuts can
/// resolve "my last order", "order VRY-8842013" or "the air fryer order".
struct OrderEntity: AppEntity, Identifiable, Hashable {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(
        name: "Order",
        numericFormat: "\(placeholder: .int) orders"
    )

    static let defaultQuery = OrderEntityQuery()

    var id: String

    @Property(title: "Reference")
    var reference: String

    @Property(title: "Status")
    var status: String

    @Property(title: "Placed on")
    var placedAt: Date

    @Property(title: "Total")
    var total: Double

    @Property(title: "Items")
    var itemCount: Int

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(reference)",
            subtitle: "\(status) · \(total.formatted(.currency(code: "GBP")))",
            image: .init(systemName: "shippingbox.fill")
        )
    }

    init(order: Order) {
        self.id = order.id
        self.reference = order.reference
        self.status = order.status
        self.placedAt = order.placedAt
        self.total = order.total
        self.itemCount = order.itemCount
    }

    @MainActor
    var order: Order? {
        get async { await IntentEnvironment.shop.order(id: id) }
    }

    static func == (lhs: OrderEntity, rhs: OrderEntity) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

struct OrderEntityQuery: EntityStringQuery {

    @MainActor
    func entities(for identifiers: [OrderEntity.ID]) async throws -> [OrderEntity] {
        var found: [OrderEntity] = []
        for id in identifiers {
            if let order = await IntentEnvironment.shop.order(id: id) {
                found.append(OrderEntity(order: order))
            }
        }
        return found
    }

    /// Matches on reference number, status, or the names of the items inside —
    /// so "the LEGO order" resolves without the user knowing the reference.
    @MainActor
    func entities(matching string: String) async throws -> [OrderEntity] {
        let query = string.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        // Reference numbers get spoken with spaces or dashes stripped.
        let digits = query.filter(\.isNumber)

        return await IntentEnvironment.shop.orders
            .filter { order in
                order.searchCorpus.contains(query)
                    || (!digits.isEmpty && order.reference.filter(\.isNumber).contains(digits))
            }
            .map(OrderEntity.init(order:))
    }

    @MainActor
    func suggestedEntities() async throws -> [OrderEntity] {
        await IntentEnvironment.shop.orders.map(OrderEntity.init(order:))
    }
}
