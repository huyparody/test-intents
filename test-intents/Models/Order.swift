import Foundation

/// A past order. Backed by `Resources/orders.json`, indexed into Spotlight.
nonisolated struct Order: Identifiable, Codable, Hashable, Sendable {
    let id: String
    let reference: String
    let placedAt: Date
    let status: String
    let items: [OrderItem]

    var total: Double {
        items.reduce(0) { $0 + $1.price * Double($1.quantity) }
    }

    var formattedTotal: String {
        total.formatted(.currency(code: "GBP"))
    }

    var itemCount: Int {
        items.reduce(0) { $0 + $1.quantity }
    }

    /// Delivered orders are "closed"; anything else is still trackable.
    var isDelivered: Bool {
        status.localizedCaseInsensitiveCompare("Delivered") == .orderedSame
    }

    /// Mock courier estimate — three days from the order date.
    var estimatedDelivery: Date {
        Calendar.current.date(byAdding: .day, value: 3, to: placedAt) ?? placedAt
    }

    /// Spoken-friendly one-liner used by the tracking intent.
    var trackingSummary: String {
        if isDelivered {
            return "was delivered on \(estimatedDelivery.formatted(date: .abbreviated, time: .omitted))"
        }
        return "is \(status.lowercased()), arriving \(estimatedDelivery.formatted(date: .abbreviated, time: .omitted))"
    }

    var searchCorpus: String {
        ([reference, status] + items.map(\.name))
            .joined(separator: " ")
            .lowercased()
    }
}

nonisolated struct OrderItem: Identifiable, Codable, Hashable, Sendable {
    let productID: String
    let name: String
    let quantity: Int
    let price: Double

    var id: String { productID }
}
