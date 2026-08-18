import Foundation
import Observation
import SwiftUI

/// Deep-link surface shared by App Intents, Spotlight and the UI.
/// Intents mutate this; `RootView` observes it.
@MainActor
@Observable
final class AppNavigation {
    static let shared = AppNavigation()

    enum Tab: String, Hashable {
        case shop, search, saved, basket, orders
    }

    /// Everything that can be pushed onto a navigation stack.
    enum Route: Hashable {
        case product(String)
        case order(String)
    }

    var selectedTab: Tab = .shop
    var shopPath: [Route] = []
    var searchPath: [Route] = []
    var savedPath: [Route] = []
    var ordersPath: [Route] = []
    var searchTerm: String = ""
    /// Set by Spotlight when the user taps an indexed order.
    var highlightedOrderID: String?

    private init() {}

    func showSavedItems() {
        savedPath.removeAll()
        selectedTab = .saved
    }

    func showBasket() {
        selectedTab = .basket
    }

    func showProduct(id: String) {
        selectedTab = .shop
        shopPath = [.product(id)]
    }

    func showSearch(term: String) {
        searchTerm = term
        searchPath.removeAll()
        selectedTab = .search
    }

    func showOrder(id: String) {
        highlightedOrderID = id
        selectedTab = .orders
        ordersPath = [.order(id)]
    }

    func showOrders() {
        highlightedOrderID = nil
        ordersPath.removeAll()
        selectedTab = .orders
    }
}
