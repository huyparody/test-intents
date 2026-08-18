import SwiftUI

// Small view atoms shared by the app's own screens (`Views/`) and by the Siri
// snippets (`Intents/`). Kept in their own folder so neither of those two
// folders has to depend on the other.

/// Stands in for real product imagery in this POC.
struct SymbolTile: View {
    let symbol: String
    var size: CGFloat = 56

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
            .fill(.quaternary)
            .frame(width: size, height: size)
            .overlay {
                Image(systemName: symbol)
                    .font(.system(size: size * 0.42))
                    .foregroundStyle(.tint)
            }
    }
}

/// Three-stop delivery timeline: Placed → Dispatched → Delivered.
struct DeliveryProgressBar: View {
    let order: Order

    private var stage: Int {
        if order.isDelivered { return 2 }
        return order.status.localizedCaseInsensitiveContains("delivery") ? 1 : 0
    }

    private let stops = ["Placed", "On its way", "Delivered"]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(stops.enumerated()), id: \.offset) { index, label in
                VStack(spacing: 4) {
                    Capsule()
                        .fill(index <= stage ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary))
                        .frame(height: 4)
                    Text(label)
                        .font(.caption2)
                        .foregroundStyle(index <= stage ? .primary : .secondary)
                }
            }
        }
    }
}
