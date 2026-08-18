import SwiftUI

struct OrderDetailView: View {
    @Environment(ShopStore.self) private var store
    @Environment(AppNavigation.self) private var navigation
    let orderID: String

    private var order: Order? { store.order(id: orderID) }

    var body: some View {
        if let order {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(order.status)
                            .font(.title3.bold())
                            .foregroundStyle(order.isDelivered ? AnyShapeStyle(.primary) : AnyShapeStyle(Color.purple))
                        Text(order.isDelivered
                             ? "Delivered on \(order.estimatedDelivery.formatted(date: .long, time: .omitted))"
                             : "Arriving \(order.estimatedDelivery.formatted(date: .long, time: .omitted))")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        DeliveryProgressBar(order: order)
                    }
                    .padding(.vertical, 6)
                }

                Section("Items") {
                    ForEach(order.items) { item in
                        if let product = store.product(id: item.productID) {
                            NavigationLink(value: AppNavigation.Route.product(product.id)) {
                                OrderItemRow(item: item, symbol: product.symbol)
                            }
                        } else {
                            OrderItemRow(item: item, symbol: "shippingbox.fill")
                        }
                    }
                }

                Section {
                    LabeledContent("Order placed", value: order.placedAt.formatted(date: .abbreviated, time: .shortened))
                    LabeledContent("Reference", value: order.reference)
                    LabeledContent("Total", value: order.formattedTotal)
                }

                Section {
                    Button {
                        for item in order.items where store.product(id: item.productID)?.inStock == true {
                            store.addToBasket(item.productID, quantity: item.quantity)
                        }
                        navigation.showBasket()
                    } label: {
                        Label("Buy it again", systemImage: "arrow.clockwise")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .navigationTitle(order.reference)
            .navigationBarTitleDisplayMode(.inline)
            // Keeps Siri's "track my order" and Spotlight ranking in sync with use.
            .userActivity("com.huyparody.very.viewOrder", isActive: true) { activity in
                activity.title = "Order \(order.reference)"
                activity.isEligibleForSearch = true
                activity.isEligibleForPrediction = true
                activity.persistentIdentifier = SpotlightIndexer.identifier(forOrder: order.id)
                activity.userInfo = ["orderID": order.id]
            }
        } else {
            ContentUnavailableView("Order not found", systemImage: "shippingbox")
        }
    }
}

private struct OrderItemRow: View {
    let item: OrderItem
    let symbol: String

    var body: some View {
        HStack(spacing: 12) {
            SymbolTile(symbol: symbol, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name).font(.subheadline.weight(.medium))
                Text("Qty \(item.quantity)").font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Text((item.price * Double(item.quantity)).formatted(.currency(code: "GBP")))
                .font(.subheadline.weight(.semibold))
        }
    }
}
