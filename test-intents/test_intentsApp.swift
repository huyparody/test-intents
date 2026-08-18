import AppIntents
import CoreSpotlight
import SwiftUI

@main
struct VeryApp: App {
    @State private var store = ShopStore.shared
    @State private var navigation = AppNavigation.shared

    init() {
        // Wire the App Intents layer before anything can run — the system can
        // launch this app in the background just to perform an intent.
        IntentEnvironment.install(shop: ShopStore.shared, router: AppNavigation.shared)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(navigation)
                .task {
                    // 1. Index the catalogue and order history into Spotlight.
                    SpotlightIndexer.indexEverything(products: store.products, orders: store.orders)
                    // 2. Let the system know which shortcut phrases exist.
                    VeryShortcuts.updateAppShortcutParameters()
                }
                // Tapping a Spotlight result routes to the right screen.
                .onContinueUserActivity(CSSearchableItemActionType) { activity in
                    guard let identifier = activity.userInfo?[CSSearchableItemActivityIdentifier] as? String,
                          let route = SpotlightIndexer.route(for: identifier) else { return }
                    switch route.kind {
                    case "product": navigation.showProduct(id: route.id)
                    case "order": navigation.showOrder(id: route.id)
                    default: break
                    }
                }
                // Spotlight's "search in app" continuation.
                .onContinueUserActivity(CSQueryContinuationActionType) { activity in
                    let term = activity.userInfo?[CSSearchQueryString] as? String ?? ""
                    navigation.showSearch(term: term)
                }
                .onContinueUserActivity("com.huyparody.very.viewProduct") { activity in
                    guard let id = activity.userInfo?["productID"] as? String else { return }
                    navigation.showProduct(id: id)
                }
                .onContinueUserActivity("com.huyparody.very.viewOrder") { activity in
                    guard let id = activity.userInfo?["orderID"] as? String else { return }
                    navigation.showOrder(id: id)
                }
        }
    }
}
