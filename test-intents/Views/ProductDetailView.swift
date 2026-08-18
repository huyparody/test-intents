import SwiftUI

struct ProductDetailView: View {
    @Environment(ShopStore.self) private var store
    @Environment(AppNavigation.self) private var navigation
    let productID: String

    @State private var quantity = 1

    private var product: Product? { store.product(id: productID) }

    var body: some View {
        if let product {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    SymbolTile(symbol: product.symbol, size: 200)
                        .frame(maxWidth: .infinity, alignment: .center)

                    VStack(alignment: .leading, spacing: 6) {
                        Text(product.brand).font(.subheadline).foregroundStyle(.secondary)
                        Text(product.name).font(.title2.bold())
                        HStack(spacing: 8) {
                            Text(product.formattedPrice).font(.title3.weight(.bold)).foregroundStyle(.purple)
                            Label(product.rating.formatted(), systemImage: "star.fill")
                                .font(.caption).foregroundStyle(.orange)
                        }
                        Text("Colour: \(product.colour)").font(.footnote).foregroundStyle(.secondary)
                        Text(product.inStock ? "In stock" : "Out of stock")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(product.inStock ? .green : .red)
                    }

                    Text(product.summary).font(.body)

                    Stepper("Quantity: \(quantity)", value: $quantity, in: 1...20)

                    VStack(spacing: 10) {
                        Button {
                            store.addToBasket(product.id, quantity: quantity)
                            navigation.showBasket()
                        } label: {
                            Label("Add to basket", systemImage: "basket.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .disabled(!product.inStock)

                        Button {
                            store.toggleSaved(product.id)
                        } label: {
                            Label(
                                store.isSaved(product.id) ? "Saved for later" : "Save for later",
                                systemImage: store.isSaved(product.id) ? "heart.fill" : "heart"
                            )
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.large)
                        .tint(.pink)
                    }
                }
                .padding()
            }
            .navigationTitle(product.name)
            .navigationBarTitleDisplayMode(.inline)
            // Donating the activity keeps Spotlight ranking fresh for viewed items.
            .userActivity("com.huyparody.very.viewProduct", isActive: true) { activity in
                activity.title = product.name
                activity.isEligibleForSearch = true
                activity.isEligibleForPrediction = true
                activity.persistentIdentifier = SpotlightIndexer.identifier(forProduct: product.id)
                activity.userInfo = ["productID": product.id]
            }
        } else {
            ContentUnavailableView("Product not found", systemImage: "questionmark.circle")
        }
    }
}
