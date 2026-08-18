import SwiftUI

struct BasketView: View {
    @Environment(ShopStore.self) private var store

    var body: some View {
        Group {
            if store.basketProducts.isEmpty {
                ContentUnavailableView(
                    "Your basket is empty",
                    systemImage: "basket",
                    description: Text("Add something from the Shop tab, or ask Siri to add it for you.")
                )
            } else {
                List {
                    Section {
                        ForEach(store.basketProducts, id: \.product.id) { line in
                            HStack(spacing: 12) {
                                SymbolTile(symbol: line.product.symbol, size: 52)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(line.product.name).font(.subheadline.weight(.medium))
                                    Text(line.product.formattedPrice)
                                        .font(.caption).foregroundStyle(.secondary)
                                    Stepper("Qty \(line.quantity)", value: Binding(
                                        get: { line.quantity },
                                        set: { store.setQuantity($0, for: line.product.id) }
                                    ), in: 0...20)
                                    .font(.caption)
                                }
                            }
                            .swipeActions {
                                Button(role: .destructive) {
                                    store.removeFromBasket(line.product.id)
                                } label: {
                                    Label("Remove", systemImage: "trash")
                                }
                                Button {
                                    store.saveForLater(line.product.id)
                                    store.removeFromBasket(line.product.id)
                                } label: {
                                    Label("Save", systemImage: "heart")
                                }
                                .tint(.pink)
                            }
                        }
                    }

                    Section {
                        HStack {
                            Text("Total").font(.headline)
                            Spacer()
                            Text(store.formattedBasketTotal).font(.headline)
                        }
                        Button("Checkout") {}
                            .buttonStyle(.borderedProminent)
                            .frame(maxWidth: .infinity)
                        Button("Empty basket", role: .destructive) { store.emptyBasket() }
                            .frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .navigationTitle("Basket")
    }
}
