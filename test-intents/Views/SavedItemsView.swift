import SwiftUI

struct SavedItemsView: View {
    @Environment(ShopStore.self) private var store

    var body: some View {
        Group {
            if store.savedProducts.isEmpty {
                ContentUnavailableView(
                    "Nothing saved yet",
                    systemImage: "heart",
                    description: Text("Tap the heart on any product, or ask Siri to save something for later.")
                )
            } else {
                List {
                    Section {
                        ForEach(store.savedProducts) { product in
                            NavigationLink(value: AppNavigation.Route.product(product.id)) {
                                ProductRow(product: product)
                            }
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    store.removeFromSaved(product.id)
                                } label: {
                                    Label("Remove", systemImage: "trash")
                                }
                            }
                            .swipeActions(edge: .leading) {
                                Button {
                                    store.moveSavedToBasket(product.id)
                                } label: {
                                    Label("Basket", systemImage: "basket.fill")
                                }
                                .tint(.purple)
                            }
                        }
                    } footer: {
                        Text("Swipe left to remove, right to move into your basket.")
                    }
                }
            }
        }
        .navigationTitle("Saved for later")
    }
}
