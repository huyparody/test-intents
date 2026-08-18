import SwiftUI

/// The dedicated order-history screen. `ShowOrdersIntent` and Spotlight order
/// results both land here.
struct OrdersView: View {
    @Environment(ShopStore.self) private var store
    @Environment(AppNavigation.self) private var navigation

    private var inFlight: [Order] { store.orders.filter { !$0.isDelivered } }
    private var past: [Order] { store.orders.filter(\.isDelivered) }

    var body: some View {
        List {
            if !inFlight.isEmpty {
                Section("On its way") {
                    ForEach(inFlight) { order in
                        NavigationLink(value: AppNavigation.Route.order(order.id)) {
                            OrderCard(order: order, highlighted: navigation.highlightedOrderID == order.id)
                        }
                    }
                }
            }

            if !past.isEmpty {
                Section("Previous orders") {
                    ForEach(past) { order in
                        NavigationLink(value: AppNavigation.Route.order(order.id)) {
                            OrderCard(order: order, highlighted: navigation.highlightedOrderID == order.id)
                        }
                        .swipeActions(edge: .leading) {
                            Button {
                                for item in order.items where store.product(id: item.productID)?.inStock == true {
                                    store.addToBasket(item.productID, quantity: item.quantity)
                                }
                                navigation.showBasket()
                            } label: {
                                Label("Buy again", systemImage: "arrow.clockwise")
                            }
                            .tint(.purple)
                        }
                    }
                }
            }

            if store.orders.isEmpty {
                ContentUnavailableView(
                    "No orders yet",
                    systemImage: "shippingbox",
                    description: Text("Anything you buy will show up here.")
                )
            }
        }
        .navigationTitle("Orders")
        .onDisappear { navigation.highlightedOrderID = nil }
    }
}

/// Richer than the plain row used elsewhere — includes the delivery timeline.
struct OrderCard: View {
    let order: Order
    var highlighted: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                SymbolTile(symbol: "shippingbox.fill", size: 44)
                VStack(alignment: .leading, spacing: 3) {
                    Text(order.reference).font(.subheadline.weight(.semibold))
                    Text(order.isDelivered
                         ? "Delivered \(order.estimatedDelivery.formatted(date: .abbreviated, time: .omitted))"
                         : "\(order.status) · arriving \(order.estimatedDelivery.formatted(date: .abbreviated, time: .omitted))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("\(order.itemCount) item(s) · \(order.formattedTotal)")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }

            if !order.isDelivered {
                DeliveryProgressBar(order: order)
            }

            Text(order.items.map(\.name).joined(separator: ", "))
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .lineLimit(1)
        }
        .padding(.vertical, 4)
        .listRowBackground(highlighted ? Color.purple.opacity(0.12) : nil)
    }
}
