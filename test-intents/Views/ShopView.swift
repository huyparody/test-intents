import SwiftUI

struct ShopView: View {
    @Environment(ShopStore.self) private var store
    @Environment(AppNavigation.self) private var navigation

    private var categories: [String] {
        Array(Set(store.products.map(\.category))).sorted()
    }

    var body: some View {
        List {
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(store.products.filter(\.inStock).prefix(6)) { product in
                            NavigationLink(value: AppNavigation.Route.product(product.id)) {
                                FeaturedCard(product: product)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
            } header: {
                Text("Trending now")
            }

            if let tracking = store.orders.first(where: { !$0.isDelivered }) {
                Section {
                    Button {
                        navigation.showOrder(id: tracking.id)
                    } label: {
                        TrackingBanner(order: tracking)
                    }
                    .buttonStyle(.plain)
                }
            }

            ForEach(categories, id: \.self) { category in
                Section(category) {
                    ForEach(store.products.filter { $0.category == category }) { product in
                        NavigationLink(value: AppNavigation.Route.product(product.id)) {
                            ProductRow(product: product)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Very")
    }
}

private struct FeaturedCard: View {
    @Environment(ShopStore.self) private var store
    let product: Product

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SymbolTile(symbol: product.symbol, size: 120)
            Text(product.name)
                .font(.subheadline.weight(.medium))
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            Text(product.formattedPrice)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.purple)
        }
        .frame(width: 140, alignment: .leading)
    }
}

struct ProductRow: View {
    @Environment(ShopStore.self) private var store
    let product: Product

    var body: some View {
        HStack(spacing: 12) {
            SymbolTile(symbol: product.symbol, size: 52)
            VStack(alignment: .leading, spacing: 3) {
                Text(product.name).font(.subheadline.weight(.medium))
                Text(product.brand).font(.caption).foregroundStyle(.secondary)
                HStack(spacing: 6) {
                    Text(product.formattedPrice).font(.subheadline.weight(.semibold))
                    Label(product.rating.formatted(), systemImage: "star.fill")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                    if !product.inStock {
                        Text("Out of stock")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.red)
                    }
                }
            }
            Spacer(minLength: 0)
            if store.isSaved(product.id) {
                Image(systemName: "heart.fill").foregroundStyle(.pink)
            }
        }
        .padding(.vertical, 2)
    }
}

/// Home-screen nudge for the order still in transit; tapping jumps to the
/// Orders tab, the same place Siri and Spotlight land on.
private struct TrackingBanner: View {
    let order: Order

    var body: some View {
        HStack(spacing: 12) {
            SymbolTile(symbol: "shippingbox.fill", size: 44)
            VStack(alignment: .leading, spacing: 3) {
                Text(order.status).font(.subheadline.weight(.semibold))
                Text("\(order.reference) · arriving \(order.estimatedDelivery.formatted(date: .abbreviated, time: .omitted))")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
        }
        .padding(.vertical, 2)
    }
}

struct OrderRow: View {
    let order: Order
    var highlighted: Bool = false

    var body: some View {
        HStack(spacing: 12) {
            SymbolTile(symbol: "shippingbox.fill", size: 44)
            VStack(alignment: .leading, spacing: 3) {
                Text(order.reference).font(.subheadline.weight(.medium))
                Text("\(order.status) · \(order.itemCount) item(s)")
                    .font(.caption).foregroundStyle(.secondary)
                Text(order.placedAt.formatted(date: .abbreviated, time: .omitted))
                    .font(.caption2).foregroundStyle(.tertiary)
            }
            Spacer(minLength: 0)
            Text(order.formattedTotal).font(.subheadline.weight(.semibold))
        }
        .padding(.vertical, 2)
        .listRowBackground(highlighted ? Color.purple.opacity(0.12) : nil)
    }
}
