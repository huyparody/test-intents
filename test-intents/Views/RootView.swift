import SwiftUI

struct RootView: View {
    @Environment(ShopStore.self) private var store
    @Environment(AppNavigation.self) private var navigation

    var body: some View {
        @Bindable var navigation = navigation

        TabView(selection: $navigation.selectedTab) {
            Tab("Shop", systemImage: "square.grid.2x2.fill", value: AppNavigation.Tab.shop) {
                NavigationStack(path: $navigation.shopPath) {
                    ShopView()
                        .navigationDestination(for: AppNavigation.Route.self) { RouteDestination(route: $0) }
                }
            }

            Tab("Search", systemImage: "magnifyingglass", value: AppNavigation.Tab.search) {
                NavigationStack(path: $navigation.searchPath) {
                    SearchView()
                        .navigationDestination(for: AppNavigation.Route.self) { RouteDestination(route: $0) }
                }
            }

            Tab("Saved", systemImage: "heart.fill", value: AppNavigation.Tab.saved) {
                NavigationStack(path: $navigation.savedPath) {
                    SavedItemsView()
                        .navigationDestination(for: AppNavigation.Route.self) { RouteDestination(route: $0) }
                }
            }
            .badge(store.savedItemIDs.count)

            Tab("Orders", systemImage: "shippingbox.fill", value: AppNavigation.Tab.orders) {
                NavigationStack(path: $navigation.ordersPath) {
                    OrdersView()
                        .navigationDestination(for: AppNavigation.Route.self) { RouteDestination(route: $0) }
                }
            }

            Tab("Basket", systemImage: "basket.fill", value: AppNavigation.Tab.basket) {
                NavigationStack {
                    BasketView()
                }
            }
            .badge(store.basketItemCount)
        }
        .tint(.purple)
    }
}


/// One place that maps a `Route` onto a screen.
struct RouteDestination: View {
    let route: AppNavigation.Route

    var body: some View {
        switch route {
        case .product(let id): ProductDetailView(productID: id)
        case .order(let id): OrderDetailView(orderID: id)
        }
    }
}
