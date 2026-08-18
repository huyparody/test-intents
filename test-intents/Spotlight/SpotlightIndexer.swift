@preconcurrency import CoreSpotlight
import Foundation
import UniformTypeIdentifiers

/// Donates products and orders to Spotlight as `CSSearchableItem`s so they show
/// up in the system search field (swipe down on the Home Screen).
enum SpotlightIndexer {

    enum Domain: String {
        case products = "com.huyparody.very.products"
        case orders = "com.huyparody.very.orders"
    }

    /// Unique identifiers are namespaced so the app can route a tap back to
    /// the right screen: `product:p-1001`, `order:o-9001`.
    static func identifier(forProduct id: String) -> String { "product:\(id)" }
    static func identifier(forOrder id: String) -> String { "order:\(id)" }

    static func route(for uniqueIdentifier: String) -> (kind: String, id: String)? {
        let parts = uniqueIdentifier.split(separator: ":", maxSplits: 1).map(String.init)
        guard parts.count == 2 else { return nil }
        return (parts[0], parts[1])
    }

    // MARK: - Indexing

    @MainActor
    static func indexEverything(products: [Product], orders: [Order]) {
        let index = CSSearchableIndex.default()
        let items = products.map(searchableItem(for:)) + orders.map(searchableItem(for:))

        // A POC-friendly reset: wipe our domains, then re-index from scratch.
        index.deleteSearchableItems(withDomainIdentifiers: [Domain.products.rawValue, Domain.orders.rawValue]) { _ in
            index.indexSearchableItems(items) { error in
                if let error {
                    print("[Spotlight] index failed: \(error.localizedDescription)")
                } else {
                    print("[Spotlight] indexed \(items.count) items")
                }
            }
        }
    }

    @MainActor
    static func reindex(product: Product) {
        CSSearchableIndex.default().indexSearchableItems([searchableItem(for: product)])
    }

    // MARK: - Item builders

    static func searchableItem(for product: Product) -> CSSearchableItem {
        let attributes = CSSearchableItemAttributeSet(contentType: .content)
        attributes.title = product.name
        attributes.contentDescription = "\(product.brand) · \(product.formattedPrice)\n\(product.summary)"
        attributes.keywords = product.keywords + [product.brand, product.category]
        attributes.displayName = product.name
        attributes.rating = NSNumber(value: product.rating)
        attributes.ratingDescription = "\(product.rating) out of 5"
        attributes.thumbnailData = SymbolThumbnail.pngData(systemName: product.symbol)

        let item = CSSearchableItem(
            uniqueIdentifier: identifier(forProduct: product.id),
            domainIdentifier: Domain.products.rawValue,
            attributeSet: attributes
        )
        item.expirationDate = .distantFuture
        return item
    }

    static func searchableItem(for order: Order) -> CSSearchableItem {
        let attributes = CSSearchableItemAttributeSet(contentType: .content)
        attributes.title = "Order \(order.reference)"
        attributes.contentDescription = """
        \(order.status) · \(order.itemCount) item(s) · \(order.formattedTotal)
        \(order.items.map(\.name).joined(separator: ", "))
        """
        attributes.keywords = ["order", "delivery", order.reference, order.status] + order.items.map(\.name)
        attributes.displayName = "Order \(order.reference)"
        attributes.contentCreationDate = order.placedAt
        attributes.thumbnailData = SymbolThumbnail.pngData(systemName: "shippingbox.fill")

        let item = CSSearchableItem(
            uniqueIdentifier: identifier(forOrder: order.id),
            domainIdentifier: Domain.orders.rawValue,
            attributeSet: attributes
        )
        item.expirationDate = .distantFuture
        return item
    }
}
