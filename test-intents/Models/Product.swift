import Foundation

/// A product in the Very catalogue. Backed by `Resources/products.json`.
nonisolated struct Product: Identifiable, Codable, Hashable, Sendable {
    let id: String
    let name: String
    let brand: String
    let category: String
    let price: Double
    let colour: String
    /// SF Symbol used in place of real product imagery for this POC.
    let symbol: String
    let summary: String
    let rating: Double
    let inStock: Bool
    let keywords: [String]

    var formattedPrice: String {
        price.formatted(.currency(code: "GBP"))
    }

    /// Everything a free-text search (in-app or Spotlight) should match against.
    var searchCorpus: String {
        ([name, brand, category, colour, summary] + keywords)
            .joined(separator: " ")
            .lowercased()
    }

    /// The corpus split into words, so search can match on word boundaries
    /// instead of raw substrings.
    var searchWords: [String] {
        searchCorpus
            .split { !$0.isLetter && !$0.isNumber }
            .map(String.init)
    }
}

nonisolated struct BasketLine: Identifiable, Codable, Hashable, Sendable {
    var productID: String
    var quantity: Int

    var id: String { productID }
}
