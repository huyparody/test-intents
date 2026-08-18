import AppIntents

/// Phrases Siri recognises without the user setting anything up.
/// Every phrase must contain `\(.applicationName)` — that's the app's
/// display name, "Very".
struct VeryShortcuts: AppShortcutsProvider {

    static var shortcutTileColor: ShortcutTileColor { .purple }

    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: ShowSavedItemsIntent(),
            phrases: [
                "Show my saved items on \(.applicationName)",
                "Show my saved items in \(.applicationName)",
                "Open my saved for later on \(.applicationName)",
                "What have I saved on \(.applicationName)",
                "\(.applicationName) saved items"
            ],
            shortTitle: "Saved items",
            systemImageName: "heart.fill"
        )

        AppShortcut(
            intent: ShowBasketIntent(),
            phrases: [
                "Show my basket on \(.applicationName)",
                "Open my basket in \(.applicationName)",
                "What's in my \(.applicationName) basket",
                "\(.applicationName) basket"
            ],
            shortTitle: "Basket",
            systemImageName: "basket.fill"
        )

        AppShortcut(
            intent: ShoppingAssistantIntent(),
            phrases: [
                "Shop on \(.applicationName)",
                "Go shopping with \(.applicationName)",
                "Help me shop on \(.applicationName)"
            ],
            shortTitle: "Shop",
            systemImageName: "sparkles"
        )

        AppShortcut(
            intent: SearchProductsIntent(),
            phrases: [
                "Search \(.applicationName)",
                "Search for a product on \(.applicationName)",
                "Search for products on \(.applicationName)",
                "Find something on \(.applicationName)",
                "Look for something on \(.applicationName)"
            ],
            shortTitle: "Search",
            systemImageName: "magnifyingglass"
        )

        AppShortcut(
            intent: SaveForLaterIntent(),
            phrases: [
                "Save \(\.$product) for later on \(.applicationName)",
                "Save an item for later on \(.applicationName)",
                "Save this for later on \(.applicationName)"
            ],
            shortTitle: "Save for later",
            systemImageName: "heart"
        )

        AppShortcut(
            intent: AddToBasketIntent(),
            phrases: [
                "Add \(\.$product) to my \(.applicationName) basket",
                "Add something to my \(.applicationName) basket",
                "Add an item to my basket on \(.applicationName)"
            ],
            shortTitle: "Add to basket",
            systemImageName: "cart.badge.plus"
        )

        AppShortcut(
            intent: TrackOrderIntent(),
            phrases: [
                "Track my order on \(.applicationName)",
                "Track my \(.applicationName) order",
                "Where is my \(.applicationName) order",
                "When is my \(.applicationName) delivery arriving",
                "\(.applicationName) order status"
            ],
            shortTitle: "Track order",
            systemImageName: "shippingbox.fill"
        )

        AppShortcut(
            intent: ShowOrdersIntent(),
            phrases: [
                "Show my orders on \(.applicationName)",
                "Open my \(.applicationName) orders",
                "What have I ordered on \(.applicationName)"
            ],
            shortTitle: "Orders",
            systemImageName: "list.bullet.rectangle"
        )

        // The category is a closed set, so it can be spoken as part of the phrase:
        // "Show trainers on Very", "Browse televisions on Very".
        AppShortcut(
            intent: BrowseCategoryIntent(),
            phrases: [
                "Show \(\.$category) on \(.applicationName)",
                "Browse \(\.$category) on \(.applicationName)",
                "Show me \(\.$category) in \(.applicationName)"
            ],
            shortTitle: "Browse",
            systemImageName: "square.grid.2x2.fill"
        )

        // A `String` parameter cannot appear inside a phrase, but an AppEntity
        // can — so this is the only way to search in ONE sentence:
        // "Find the Ninja air fryer on Very". Siri matches the spoken text
        // through `ProductEntityQuery.entities(matching:)`.
        //
        // `ReorderIntent` deliberately has no phrase here: AppShortcutsProvider
        // allows a maximum of 10 shortcuts and this slot is worth more. It is
        // still runnable from the Shortcuts app.
        AppShortcut(
            intent: OpenProductIntent(),
            phrases: [
                "Find \(\.$product) on \(.applicationName)",
                "Show me \(\.$product) on \(.applicationName)",
                "Open \(\.$product) on \(.applicationName)",
                "How much is \(\.$product) on \(.applicationName)"
            ],
            shortTitle: "Find a product",
            systemImageName: "magnifyingglass.circle.fill"
        )
    }
}
