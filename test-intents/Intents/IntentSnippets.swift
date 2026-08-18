import SwiftUI

/// Compact views Siri renders inline as intent snippets.
struct ProductSnippetView: View {
    let product: Product
    var caption: String?

    var body: some View {
        HStack(spacing: 14) {
            SymbolTile(symbol: product.symbol, size: 56)
            VStack(alignment: .leading, spacing: 3) {
                Text(product.name).font(.headline)
                Text(product.brand).font(.subheadline).foregroundStyle(.secondary)
                Text(product.formattedPrice).font(.subheadline.weight(.semibold))
                if let caption {
                    Text(caption).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
    }
}

struct ProductListSnippetView: View {
    let title: String
    let products: [Product]
    var footer: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline)
            if products.isEmpty {
                Text("Nothing here yet.").font(.subheadline).foregroundStyle(.secondary)
            }
            ForEach(products.prefix(5)) { product in
                HStack(spacing: 12) {
                    SymbolTile(symbol: product.symbol, size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(product.name).font(.subheadline.weight(.medium)).lineLimit(1)
                        Text("\(product.brand) · \(product.formattedPrice)")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
            }
            if let footer {
                Divider()
                Text(footer).font(.subheadline.weight(.semibold))
            }
        }
        .padding(14)
    }
}

struct BasketSnippetView: View {
    let lines: [(product: Product, quantity: Int)]
    let total: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Your basket").font(.headline)
            if lines.isEmpty {
                Text("Your basket is empty.").font(.subheadline).foregroundStyle(.secondary)
            }
            ForEach(lines.prefix(5), id: \.product.id) { line in
                HStack(spacing: 12) {
                    SymbolTile(symbol: line.product.symbol, size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(line.product.name).font(.subheadline.weight(.medium)).lineLimit(1)
                        Text("Qty \(line.quantity) · \(line.product.formattedPrice)")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
            }
            if !lines.isEmpty {
                Divider()
                HStack {
                    Text("Total").font(.subheadline)
                    Spacer()
                    Text(total).font(.subheadline.weight(.semibold))
                }
            }
        }
        .padding(14)
    }
}


struct OrderSnippetView: View {
    let order: Order

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                SymbolTile(symbol: "shippingbox.fill", size: 48)
                VStack(alignment: .leading, spacing: 3) {
                    Text(order.reference).font(.headline)
                    Text(order.status)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(order.isDelivered ? AnyShapeStyle(.secondary) : AnyShapeStyle(.tint))
                    Text(order.isDelivered ? "Delivered" : "Arriving \(order.estimatedDelivery.formatted(date: .abbreviated, time: .omitted))")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }

            DeliveryProgressBar(order: order)

            ForEach(order.items) { item in
                HStack {
                    Text("\(item.quantity) × \(item.name)")
                        .font(.caption).lineLimit(1)
                    Spacer(minLength: 8)
                    Text((item.price * Double(item.quantity)).formatted(.currency(code: "GBP")))
                        .font(.caption).foregroundStyle(.secondary)
                }
            }

            Divider()
            HStack {
                Text("Total").font(.subheadline)
                Spacer()
                Text(order.formattedTotal).font(.subheadline.weight(.semibold))
            }
        }
        .padding(14)
    }
}

struct OrderListSnippetView: View {
    let orders: [Order]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Your orders").font(.headline)
            ForEach(orders.prefix(5)) { order in
                HStack(spacing: 12) {
                    SymbolTile(symbol: "shippingbox.fill", size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(order.reference).font(.subheadline.weight(.medium))
                        Text("\(order.status) · \(order.itemCount) item(s)")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                    Text(order.formattedTotal).font(.caption.weight(.semibold))
                }
            }
        }
        .padding(14)
    }
}
