import SwiftUI

struct SearchView: View {
    @Environment(ShopStore.self) private var store
    @Environment(AppNavigation.self) private var navigation

    var body: some View {
        @Bindable var navigation = navigation
        let results = store.search(navigation.searchTerm)

        List {
            if navigation.searchTerm.isEmpty {
                Section("Popular searches") {
                    ForEach(["air fryer", "trainers", "hoodie", "tv", "airpods"], id: \.self) { term in
                        Button(term.capitalized) { navigation.searchTerm = term }
                    }
                }
            } else if results.isEmpty {
                ContentUnavailableView.search(text: navigation.searchTerm)
            } else {
                Section("\(results.count) result(s)") {
                    ForEach(results) { product in
                        NavigationLink(value: AppNavigation.Route.product(product.id)) {
                            ProductRow(product: product)
                        }
                    }
                }
            }
        }
        .searchable(text: $navigation.searchTerm, prompt: "Search Very")
        .navigationTitle("Search")
    }
}
