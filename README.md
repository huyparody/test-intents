# Very — POC App Intents / Siri / Spotlight cho ứng dụng e-commerce

Ứng dụng SwiftUI tối giản dùng để **thử nghiệm và chuyển giao tầng App Intents**.
Toàn bộ dữ liệu là mock JSON; phần đáng giá không nằm ở UI mà ở `Intents/` và
cách nó nối vào phần còn lại của app.

> **Chỉ cần port sang dự án khác?** Đọc [`AGENTS.md`](AGENTS.md) (~1.5k token) —
> tự chứa, đủ để viết adapter mà không cần file này (~6k token) hay source
> (~13k token). File dưới đây dành cho người muốn hiểu *tại sao* thiết kế như vậy.

| | |
|---|---|
| Xcode / SDK | 26.3 / iOS 26.2 |
| Deployment target | iOS 26.2 (App Intents cần iOS 16+, các API dùng ở đây cần iOS 18+) |
| Ngôn ngữ | **Swift 6 language mode**, `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`, `SWIFT_APPROACHABLE_CONCURRENCY = YES` |
| App display name | **Very** (`INFOPLIST_KEY_CFBundleDisplayName`) — Siri đọc tên này trong câu lệnh |
| Trạng thái | Clean build Debug + Release, 0 warning / 0 error dưới strict concurrency; đã chạy và tap kiểm thử trên iPhone 17 Pro simulator |
| Entitlement | **Không cần** — App Intents khác SiriKit, không cần capability nào |

---

## 1. Bản đồ dự án

```
test-intents/
├── test_intentsApp.swift        @main — điểm nối Spotlight ↔ navigation
│
├── Models/                      ❶ DOMAIN — struct thuần, không import UI
│   ├── Product.swift               Product, BasketLine
│   └── Order.swift                 Order, OrderItem
│
├── Resources/                   ❶ mock data
│   ├── products.json               12 sản phẩm
│   └── orders.json                 3 đơn hàng
│
├── Store/                       ❷ STATE + ROUTER — implementation của 2 protocol
│   ├── ShopStore.swift             nguồn sự thật: catalogue, basket, saved
│   ├── AppNavigation.swift         tab + navigation path, để intent điều khiển UI
│   └── ShopStore+Intents.swift     ★ conformance — file bạn THAY khi port
│
├── Components/                  ❸ view atom dùng chung
│   └── SharedComponents.swift      SymbolTile, DeliveryProgressBar
│
├── Views/                       ❹ NATIVE SWIFTUI — UI của app, KHÔNG dính App Intents
│   ├── RootView.swift              TabView 5 tab + RouteDestination
│   ├── ShopView.swift              trang chủ, ProductRow, OrderRow, banner tracking
│   ├── SearchView.swift            .searchable + kết quả
│   ├── ProductDetailView.swift     product page
│   ├── SavedItemsView.swift        save for later
│   ├── BasketView.swift            giỏ hàng
│   ├── OrdersView.swift            lịch sử đơn, OrderCard
│   └── OrderDetailView.swift       chi tiết đơn
│
├── Intents/                     ❺ APP INTENTS — phần cần port sang dự án thật
│   ├── IntentEnvironment.swift     ★ SEAM: 2 protocol + điểm wiring duy nhất
│   ├── PortingExample.swift        adapter mẫu cho codebase khác (compile được, không wire)
│   ├── ProductEntity.swift         ProductEntity, SavedItemEntity + query, ShoppingAction
│   ├── OrderEntity.swift           OrderEntity + query
│   ├── ShopIntents.swift           9 intent (browse/saved/basket/search) + ProductCategory
│   ├── OrderIntents.swift          3 intent về đơn hàng
│   ├── ShoppingAssistantIntent.swift  luồng hội thoại nhiều lượt
│   ├── VeryShortcuts.swift         AppShortcutsProvider — câu lệnh Siri
│   └── IntentSnippets.swift        SwiftUI view Siri render inline
│
└── Spotlight/                   ❻ CORESPOTLIGHT
    ├── SpotlightIndexer.swift      index products + orders, route identifier
    └── SymbolThumbnail.swift       render SF Symbol → PNG làm thumbnail
```

### Đâu là native SwiftUI, đâu là logic intent

| Thư mục | Bản chất | Khi ốp vào dự án thật |
|---|---|---|
| `Views/` | **Native SwiftUI thuần.** Không `import AppIntents`, không biết Siri tồn tại. | ❌ Bỏ — bạn đã có UI riêng |
| `Components/` | View atom dùng chung cho cả `Views/` và snippet | ⚠️ Chỉ lấy nếu muốn dùng snippet mẫu |
| `Models/` | Struct thuần `Sendable`, không phụ thuộc gì — đóng vai **DTO của tầng intent** | ✅ Copy — adapter map model thật của bạn sang 2 struct này |
| `Store/` | Implementation POC của 2 protocol trong `IntentEnvironment.swift` | ⚠️ Thay bằng adapter của bạn (mục 6) |
| `Intents/` | **Toàn bộ logic App Intents.** | ✅ Đây là thứ cần port |
| `Spotlight/` | CoreSpotlight indexing | ✅ Port được gần như nguyên vẹn |

Kiểm chứng nhanh ranh giới này:

```bash
grep -rl "import AppIntents" test-intents/Views/          # không ra gì
grep -rl "import SwiftUI" test-intents/Models/            # không ra gì
grep -rl "ShopStore\|AppNavigation" test-intents/Intents/ # CHỈ IntentEnvironment.swift
```

Dòng thứ ba là điều quan trọng nhất cho việc port: **13 intent không hề biết
`ShopStore` tồn tại.** Chúng chỉ nói chuyện với 2 protocol.

### Đồ thị phụ thuộc

```
                    Models/  ◄───────────────┐
                       ▲                     │  (DTO)
                       │                     │
   Views/  ──►  Store/ ─┼─ conform ──►  ShopIntentsDataSource
                       │                ShopIntentsRouter
                       │                     ▲
                  Components/                │  (chỉ nói chuyện qua protocol)
                       ▲                     │
                       └──────────────  Intents/
```

Hai điều cố ý:

- **Không có mũi tên nào từ `Views/` sang `Intents/`.** Intent điều khiển UI gián
  tiếp qua `ShopIntentsRouter`, không gọi thẳng vào View.
- **Không có mũi tên nào từ `Intents/` sang `Store/`.** `Store/` *conform* vào
  protocol do `Intents/` định nghĩa — chiều phụ thuộc bị đảo ngược. Đây chính là
  thứ khiến tầng intent bê đi được nguyên khối.

---

## 2. Danh mục intent

13 intent, 3 entity, 2 enum.

### Entity — cách Siri hiểu "đồ vật" trong app

| Type | Query | Vai trò |
|---|---|---|
| `ProductEntity` | `ProductEntityQuery: EntityStringQuery` | Siri map text người dùng nói → sản phẩm qua `entities(matching:)` |
| `SavedItemEntity` | `SavedItemQuery: EntityQuery` | chỉ liệt kê đồ đã lưu (không cần match text) |
| `OrderEntity` | `OrderEntityQuery: EntityStringQuery` | match theo mã đơn, trạng thái, **và tên sản phẩm bên trong** |
| `ShoppingAction` | `AppEnum` | add to basket / save for later |
| `ProductCategory` | `AppEnum` | 12 department, dùng được trong phrase |

### Intent

| Intent | Tham số | `openAppWhenRun` | Kết quả |
|---|---|:---:|---|
| `ShowSavedItemsIntent` | – | ✅ | dialog + snippet |
| `ShowBasketIntent` | – | ✅ | dialog + snippet |
| `ShowOrdersIntent` | – | ✅ | dialog + snippet |
| `OpenProductIntent` | `product` | ✅ | dialog + snippet |
| `SaveForLaterIntent` | `product` | ❌ | dialog + snippet |
| `RemoveFromSavedIntent` | `item` | ❌ | dialog, có `requestConfirmation` |
| `AddToBasketIntent` | `product`, `quantity: Int?` | ❌ | hỏi số lượng nếu thiếu |
| `MoveSavedItemToBasketIntent` | `item` | ❌ | dialog + snippet |
| `SearchProductsIntent` | `searchTerm: String`, `openApp` | ❌ | `ReturnsValue<[ProductEntity]>` |
| `BrowseCategoryIntent` | `category`, `openApp` | ❌ | `ReturnsValue<[ProductEntity]>` |
| `TrackOrderIntent` | `order: OrderEntity?` | ❌ | dialog + snippet, disambiguation |
| `ReorderIntent` | `order: OrderEntity?` | ❌ | confirmation trước khi đổi basket |
| `ShoppingAssistantIntent` | 4 tham số optional | ❌ | hội thoại 5 lượt |

**`openAppWhenRun = true`** → chạy xong thì đưa app lên foreground. Dùng cho
intent mang tính "mở màn X". **`false`** → chạy nền, Siri chỉ đọc dialog + hiện
snippet, app không bật lên. Đây là quyết định UX quan trọng nhất khi thiết kế
intent: người dùng đang lái xe hỏi "giỏ hàng có gì" thì không nên mở app.

---

## 3. Luồng hoạt động

### 3.1 Intent chạy nền (`openAppWhenRun = false`)

```
"Hey Siri, save the Ninja air fryer for later on Very"
        │
        ▼
  Siri matcher  ──► khớp phrase trong VeryShortcuts
        │           "Save \(\.$product) for later on \(.applicationName)"
        ▼
  ProductEntityQuery.entities(matching: "the Ninja air fryer")
        │           → IntentEnvironment.shop.search() → [Product]
        ▼
  SaveForLaterIntent.perform()          ← chạy TRONG process của app
        │           await IntentEnvironment.shop.saveForLater(id)
        │           → ShopStore ghi UserDefaults
        │           SpotlightIndexer.reindex(product:)
        ▼
  .result(dialog:) { ProductSnippetView }
        │
        ▼
  Siri đọc dialog + render snippet. App không mở.
```

### 3.2 Intent mở app (`openAppWhenRun = true`)

```
"Hey Siri, show my saved items on Very"
        │
        ▼
  ShowSavedItemsIntent.perform()
        │
        │  ①  AppNavigation.shared.showSavedItems()   ← đổi state TRƯỚC
        │         selectedTab = .saved
        │         savedPath.removeAll()
        │
        │  ②  return .result(dialog:) { snippet }
        ▼
  Hệ thống đưa app lên foreground
        │
        ▼
  RootView đang observe AppNavigation (@Observable)
  → TabView selection đổi → SavedItemsView hiện ra
```

> **Thứ tự quan trọng.** Phải mutate `AppNavigation` **trước** khi `perform()`
> return. Nếu để sau, app đã lên foreground với tab cũ rồi mới nhảy — người dùng
> thấy giật một nhịp.

### 3.3 Hội thoại nhiều lượt (`ShoppingAssistantIntent`)

```
User : Hey Siri, shop on Very
Siri : What are you looking for on Very?              ← $searchTerm.requestValue
User : an air fryer
       │  ShopStore.search("an air fryer")
Siri : I found 2 results. Which one did you mean?     ← $product.requestDisambiguation
User : the Ninja one
Siri : Add to basket, or save for later?              ← $action.requestDisambiguation
User : add to basket
Siri : How many Ninja Air Fryer Max would you like?   ← $quantity.requestValue
User : two
Siri : Add 2 Ninja Air Fryer Max for £299.98?         ← requestConfirmation
User : yes
       │  ShopStore.addToBasket(id, quantity: 2)
Siri : Done. Your basket now has 2 items…             ← dialog + BasketSnippetView
```

**Kỹ thuật cốt lõi:** khai báo **tất cả** `@Parameter` là `Optional`.

```swift
@Parameter(title: "Search term") var searchTerm: String?
@Parameter(title: "Product")     var product: ProductEntity?
@Parameter(title: "Action")      var action: ShoppingAction?
@Parameter(title: "Quantity")    var quantity: Int?
```

Nếu để non-optional, framework tự resolve từng tham số **trước khi** `perform()`
chạy — bạn mất quyền kiểm soát thứ tự và không chèn được logic ở giữa (ví dụ
"chỉ hỏi khi có nhiều hơn 1 kết quả"). Để Optional thì `perform()` tự lái toàn
bộ kịch bản, đọc từ trên xuống như một hàm bình thường.

Cùng kỹ thuật đó ở `TrackOrderIntent`: 1 đơn đang giao thì trả lời luôn, nhiều
đơn mới hỏi lại — logic nằm trong `resolveOrder(store:)`.

### 3.4 Spotlight → màn hình

```
App khởi động
   └─ RootView.task
        └─ SpotlightIndexer.indexEverything(products:orders:)
             ├─ deleteSearchableItems(withDomainIdentifiers:)   ← reset 2 domain
             └─ indexSearchableItems([CSSearchableItem])
                    uniqueIdentifier = "product:p-1005" / "order:o-9001"

User vuốt xuống Home Screen, gõ "air fryer", tap kết quả
   └─ .onContinueUserActivity(CSSearchableItemActionType)
        └─ userInfo[CSSearchableItemActivityIdentifier] = "product:p-1005"
             └─ SpotlightIndexer.route(for:) → (kind: "product", id: "p-1005")
                  └─ AppNavigation.showProduct(id:) → push ProductDetailView
```

App còn xử lý 2 activity nữa: `CSQueryContinuationActionType` ("search in app")
và activity donate khi xem chi tiết product/order (`.userActivity(...)`), giúp
Spotlight xếp hạng theo thói quen dùng.

### 3.5 Process model — điều dễ sai nhất

POC này **không có App Intents Extension**, nên `perform()` chạy trong process
của chính app, kể cả khi app đang tắt (hệ thống khởi động nó ở background).

Hệ quả bắt buộc phải xử lý:

- State phải **persist**, không được chỉ giữ trong RAM. `ShopStore` ghi
  `UserDefaults` sau mỗi lần đổi basket/saved.
- Nếu app đang chạy, intent dùng **chung instance** `ShopStore.shared` → UI cập
  nhật tức thì nhờ `@Observable`.
- Mọi thứ đụng vào store đều `@MainActor`.

Nếu dự án thật của bạn tách intent ra Extension riêng, `UserDefaults.standard`
sẽ **không** dùng chung được — phải đổi sang App Group
(`UserDefaults(suiteName:)`) hoặc shared container.

### 3.6 Mô hình concurrency (Swift 6)

Dự án bật **Swift 6 language mode** — strict concurrency là *error*, không phải
warning — cộng với `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`. Ba quy tắc rút ra:

**① Tầng UI + state mặc định là MainActor.** Nhờ default isolation, `ShopStore`,
`AppNavigation` và toàn bộ View không cần rắc `@MainActor` khắp nơi.

**② Model domain phải `nonisolated`.**

```swift
nonisolated struct Product: Identifiable, Codable, Hashable, Sendable { … }
nonisolated struct Order:   Identifiable, Codable, Hashable, Sendable { … }
```

Nếu không, default isolation kéo cả struct value vào MainActor và `AppEntity`
init — vốn nonisolated — không đọc được computed property của nó:

```
error: main actor-isolated property 'total' can not be referenced
       from a nonisolated context
```

Model domain là value type `Sendable`, đưa vào actor là sai về mô hình: nó phải
đi lại tự do giữa các isolation domain.

**③ `perform()` đánh dấu `@MainActor` một cách tường minh.**

```swift
@MainActor
func perform() async throws -> some IntentResult & ProvidesDialog { … }
```

`AppIntent.perform()` là yêu cầu protocol *nonisolated async*. Một hàm
MainActor-isolated vẫn thỏa mãn được (caller `await` và hop sang main actor), nên
đây là cách hợp lệ để chạm vào store mà không phải rải `await MainActor.run`.
Các static của `SpotlightIndexer` cũng vậy.

Ngoài ra `SpotlightIndexer` dùng `@preconcurrency import CoreSpotlight`, vì
`CSSearchableIndex` và `CSSearchableItem` chưa `Sendable` — không có nó thì
closure completion handler sẽ báo lỗi capture non-Sendable.

> **Bẫy khi đổi sang Swift 6:** build tăng dần có thể vẫn *pass* bằng cache của
> Swift 5. Phải `rm -rf` DerivedData rồi build lại mới thấy lỗi thật. Đây chính
> là cách hai lỗi isolation ở trên lộ ra.

---

## 4. Câu lệnh Siri

`VeryShortcuts.swift` — `AppShortcutsProvider` đăng ký sẵn 10 câu lệnh, người
dùng không phải cấu hình gì.

- "Show my saved items on Very"
- "Show my basket on Very"
- "Show my orders on Very"
- "Track my order on Very" / "Where is my Very order"
- "Search Very" → Siri hỏi lại "What are you looking for?"
- "Find *the Ninja air fryer* on Very" / "How much is *X* on Very"
- "Show *trainers* on Very"
- "Save *X* for later on Very"
- "Add *X* to my Very basket"
- "Shop on Very" → luồng hội thoại đầy đủ

### Quy tắc bắt buộc

1. **Mọi phrase phải chứa `\(.applicationName)`.** Thiếu là crash lúc build
   hoặc phrase bị bỏ qua.
2. **Chỉ nhét được `AppEntity` / `AppEnum` vào phrase, không nhét được `String`.**
   Đây là lý do có tới 3 đường search khác nhau:

   | Muốn | Cách làm | Số lượt |
   |---|---|:---:|
   | Free text bất kỳ | `SearchProductsIntent` (`String`) | 2 |
   | Gọi tên sản phẩm trong 1 câu | `OpenProductIntent` (`ProductEntity`) | 1 |
   | Theo department | `BrowseCategoryIntent` (`AppEnum`) | 1 |

3. **Tối đa 10 shortcut mỗi app.** Đang dùng đủ 10 — `RemoveFromSavedIntent`,
   `MoveSavedItemToBasketIntent`, `ReorderIntent` cố ý không có phrase (vẫn chạy
   được từ app Shortcuts).
4. Gọi `VeryShortcuts.updateAppShortcutParameters()` mỗi khi dữ liệu entity đổi,
   để Siri cập nhật danh sách giá trị nói được. POC gọi trong `RootView.task`.
5. App **phải được mở ít nhất 1 lần** sau khi cài thì shortcut mới đăng ký.

---

## 5. Thuật toán search

`ShopStore.search(_:)` dùng chung cho UI, `ProductEntityQuery` và intent hội
thoại — sửa một chỗ, cả ba đường cùng tốt lên. Hai luật quan trọng cho voice:

- **AND trên toàn bộ token.** Nếu OR, "air fryer" trả về cả AirPods Pro lẫn
  Nike Air Max 90. Đây là bug thật đã gặp khi test.
- **Khớp theo đầu từ, không phải substring thô** (`searchWords` trong
  `Product.swift`), nếu không "air" khớp vào giữa những từ không liên quan.

---

## 6. Ốp tầng App Intents vào dự án thật

### Bước 0 — kiểm tra điều kiện

- [ ] Deployment target ≥ **iOS 18** — ràng buộc đến từ đúng một API:
      `requestConfirmation(conditions:actionName:dialog:)` (`@available(iOS 18.0)`).
      Muốn hạ xuống iOS 16/17 thì đổi 2 chỗ gọi nó sang bản cũ
      `requestConfirmation(result:)` (deprecated nhưng vẫn chạy); phần còn lại
      của `Intents/` chỉ cần iOS 16.
- [ ] Không cần entitlement, không cần provisioning gì thêm
- [ ] Dự án chưa có `AppShortcutsProvider` nào khác — **mỗi app chỉ được 1**
- [ ] Nếu dự án bạn còn Swift 5 mode: code này vẫn compile được. Nếu đã Swift 6:
      giữ nguyên `nonisolated` trên model và `@MainActor` trên `perform()` (mục 3.6)

### Bước 1 — copy file

Tầng intent đã được tách sẵn: nó **không tham chiếu bất kỳ type nào của app**,
chỉ nói chuyện qua 2 protocol trong `IntentEnvironment.swift`. Copy nguyên khối:

```
Intents/IntentEnvironment.swift       ★ 2 protocol + điểm wiring
Intents/ProductEntity.swift
Intents/OrderEntity.swift
Intents/ShopIntents.swift
Intents/OrderIntents.swift
Intents/ShoppingAssistantIntent.swift
Intents/VeryShortcuts.swift
Intents/IntentSnippets.swift          ← chỉ nếu muốn dùng snippet mẫu
Components/SharedComponents.swift     ← đi kèm IntentSnippets
Spotlight/SpotlightIndexer.swift
Spotlight/SymbolThumbnail.swift

Models/Product.swift                  ← DTO của tầng intent, xem bên dưới
Models/Order.swift
```

**Không** copy `Views/`, `Store/`, `Resources/`, `PortingExample.swift`
(`PortingExample.swift` chỉ để đọc — nó chứa type giả lập, copy vào là thừa).

Sau khi copy, dự án **compile ngay** mà chưa cần adapter: `IntentEnvironment`
tự dùng placeholder. Chạy thử intent lúc này sẽ trip assertion nhắc bạn gọi
`install(shop:router:)` — đó là bước 2 và 3.

> `Models/` là struct thuần `Sendable`, không phụ thuộc gì — nó đóng vai
> **DTO của tầng intent**, không phải model domain của bạn. Việc của adapter là
> map model thật → 2 struct này. Đây là lý do bạn không phải sửa 13 intent khi
> field backend đổi tên.

### Bước 2 — implement 2 protocol

Toàn bộ bề mặt tiếp xúc nằm trong `Intents/IntentEnvironment.swift`:

```swift
@MainActor
protocol ShopIntentsDataSource {
    var products: [Product] { get async }
    var orders: [Order] { get async }
    var savedProducts: [Product] { get async }
    var basketProducts: [(product: Product, quantity: Int)] { get async }
    var basketItemCount: Int { get async }
    var formattedBasketTotal: String { get async }

    func product(id: String) async -> Product?
    func order(id: String) async -> Order?
    func search(_ term: String) async -> [Product]
    func isSaved(_ productID: String) async -> Bool

    @discardableResult func saveForLater(_ productID: String) async -> Bool
    @discardableResult func removeFromSaved(_ productID: String) async -> Bool
    @discardableResult func addToBasket(_ productID: String, quantity: Int) async -> Int
    @discardableResult func moveSavedToBasket(_ productID: String, quantity: Int) async -> Bool
}

@MainActor
protocol ShopIntentsRouter {
    func showSavedItems()
    func showBasket()
    func showOrders()
    func showProduct(id: String)
    func showOrder(id: String)
    func showSearch(term: String)
}
```

**Mọi thứ đều `async` là có chủ ý.** Dự án thật lấy dữ liệu từ repository, DB
hoặc network. Nếu store của bạn đồng bộ thì cũng không sao — trong Swift, hàm
**sync thoả mãn được yêu cầu `async`** mà không cần sửa gì (đó chính là cách
`ShopStore` của POC conform: `extension ShopStore: ShopIntentsDataSource {}`,
đúng một dòng).

Xem **`Intents/PortingExample.swift`** — adapter đầy đủ cho một codebase khác hẳn
(`CatalogueItem`/`sku`/`priceMinorUnits`, repository `actor` async throws,
`AppCoordinator` deep link). File đó **compile được** nên nó không thể lỗi thời,
nhưng không được wire vào app. Cấu trúc:

```swift
@MainActor
final class MyShopAdapter: ShopIntentsDataSource {
    private let catalogue = CatalogueAPI()      // service thật của bạn

    // Map một chỗ duy nhất. Backend đổi tên field → sửa đúng hàm này.
    private func map(_ item: CatalogueItem) -> Product {
        Product(id: item.sku, name: item.title, brand: item.vendor, …)
    }

    var products: [Product] {
        get async { ((try? await catalogue.fetchAll()) ?? []).map(map) }
    }

    func search(_ term: String) async -> [Product] {
        ((try? await catalogue.query(term)) ?? []).map(map)
    }
    // …
}
```

Chú ý cách adapter **nuốt lỗi thành kết quả rỗng**. Intent không cần biết việc
fetch có thể fail; Siri nói "I couldn't find anything" thay vì văng lỗi khó hiểu.
Quyết định policy này ở đây một lần, thay vì rải trong 13 intent.

### Bước 3 — wiring, đúng một chỗ

```swift
@main
struct MyRealApp: App {
    init() {
        IntentEnvironment.install(shop: MyShopAdapter(), router: MyRouter())
    }
    …
}
```

`IntentEnvironment.swift` **không tham chiếu bất kỳ type nào của app** nên copy
sang là compile ngay. Trước khi `install` được gọi, nó dùng placeholder trả về
dữ liệu rỗng và bắn `assertionFailure` ở debug — ồn ào lúc phát triển, im lặng
ở production thay vì crash trước mặt người dùng.

Phải chạy **trước khi bất kỳ intent nào chạy**. Nhớ rằng hệ thống có thể khởi
động app ở background chỉ để chạy intent — nên đặt trong `App.init()` hoặc
`didFinishLaunching`, **không** đặt trong `.task` của một View (view có thể chưa
bao giờ xuất hiện).

Cùng cơ chế đó dùng để test intent — inject fake rồi gọi thẳng `perform()`:

```swift
@Test @MainActor func savingAnItem() async throws {
    IntentEnvironment.installForTesting(shop: FakeShop(products: [.fixture]),
                                        router: FakeRouter())
    let intent = SaveForLaterIntent()
    intent.product = ProductEntity(product: .fixture)
    _ = try await intent.perform()
    // assert…
}
```

> **POC này chưa có test target** — đoạn trên là mẫu, chưa chạy được nếu copy
> nguyên. Bạn cần tự thêm unit test target vào dự án thật.

### Bước 3.5 — router: nối vào cái bạn đã có

`ShopIntentsRouter` chỉ yêu cầu "sau khi gọi hàm này, app hiện đúng màn". Backing
bằng gì cũng được:

| Dự án bạn dùng | Cách implement |
|---|---|
| SwiftUI `NavigationPath` | set path như `AppNavigation` của POC |
| UIKit coordinator | gọi `coordinator.push(...)` |
| Deep link URL | `AppCoordinator.shared.push("myapp://basket")` |
| Redux/TCA | dispatch action |

Chỉ intent có `openAppWhenRun = true` mới cần router (4 trong 13 cái).

### Bước 3.6 — snippet và ảnh sản phẩm

`IntentSnippets.swift` vẽ ảnh bằng `SymbolTile`, tức là **SF Symbol**, vì POC
không có ảnh thật. Dự án thật gần như chắc chắn dùng URL ảnh — và trong snippet
của Siri, `AsyncImage` **không đáng tin**: snippet render trong tiến trình của
Siri với vòng đời rất ngắn, ảnh tải dở sẽ hiện ô trống.

Hai lựa chọn:

1. **Bỏ `IntentSnippets.swift`**, tự viết snippet theo design system của bạn.
2. **Giữ nhưng đổi nguồn ảnh**: prefetch thành `Data` rồi `Image(uiImage:)`.
   Nghĩa là DTO `Product` cần thêm field `imageData: Data?` và adapter phải lấy
   ảnh từ cache sẵn có (không tải mới trong lúc intent chạy).

Trường `symbol: String` trong `Product` là dấu vết của POC — nếu đi hướng (1)
thì xoá luôn field đó.

### Bước 4 — map model

`ProductEntity`, `OrderEntity` đang khởi tạo từ `Product` / `Order` của POC.
Đổi `init` sang model thật:

```swift
init(product: YourProductModel) {
    self.id = product.sku            // ID phải ỔN ĐỊNH giữa các phiên
    self.name = product.displayName
    self.price = product.price.amount
    // …
}
```

> **`id` phải ổn định.** Shortcuts lưu entity ID vào shortcut người dùng tạo. ID
> đổi sau mỗi lần fetch (kiểu UUID sinh mới) sẽ làm shortcut cũ hỏng im lặng.

### Bước 5 — `AppShortcutsProvider`

- Đổi tên `VeryShortcuts` → tên app bạn.
- Rà lại phrase cho khớp tên app thật (giữ `\(.applicationName)`).
- Nhớ giới hạn 10 — chọn 10 câu **giá trị nhất**, phần còn lại để người dùng tự
  tạo trong Shortcuts.
- Cân nhắc `AppShortcutsProvider` phrase đa ngôn ngữ nếu app có localization:
  phrase nằm trong String Catalog, cần dịch riêng cho từng locale Siri hỗ trợ.

### Bước 6 — Spotlight

Trong `SpotlightIndexer.swift`, sửa:

```swift
enum Domain: String {
    case products = "com.huyparody.very.products"   // ⚠️ đổi sang bundle id thật
    case orders = "com.huyparody.very.orders"
}
```

Rồi cân nhắc:

- POC xoá sạch và index lại toàn bộ mỗi lần mở app — ổn với 15 item, **không ổn**
  với catalogue thật. Với dữ liệu lớn: index theo lô, index nền, hoặc dùng
  `CSSearchableIndex` client state để index tăng dần.
- **Khi user đăng xuất phải xoá index** (`deleteSearchableItems(withDomainIdentifiers:)`),
  nếu không đơn hàng của người này lộ sang phiên của người kia.
- Chỉ index nội dung không nhạy cảm.
- `SymbolThumbnail` render SF Symbol thay ảnh thật — dự án thật nên đổi sang
  `attributeSet.thumbnailURL` trỏ vào ảnh đã cache.

### Bước 7 — checklist chuỗi hardcode

| Chỗ | Hiện tại | Đổi thành |
|---|---|---|
| Currency | `.currency(code: "GBP")` — nằm ở 7 file | locale/currency thật |
| Domain identifier | `com.huyparody.very.products` / `.orders` | bundle id của bạn |
| Activity type | `com.huyparody.very.viewProduct` / `viewOrder` | của bạn |
| Tên app trong dialog | chuỗi "on Very" trong `ShopIntentError`, `OrderIntentError`, dialog của `SearchProductsIntent`, `parameterSummary` của `BrowseCategoryIntent` | tên app thật |
| `ProductCategory` | 12 case hardcode khớp JSON | category thật (hoặc chuyển sang `AppEntity` nếu động) |

Rà lại toàn bộ bằng:

```bash
grep -rn "GBP\|com\.huyparody\|on Very" test-intents/Intents/ test-intents/Spotlight/
```

> `ProductCategory` là `AppEnum` nên **cố định lúc compile**. Nếu department của
> bạn lấy từ server, phải đổi sang `AppEntity` + query — đánh đổi: mất khả năng
> nói thẳng category trong phrase.

---

## 7. Cạm bẫy đã gặp thật khi làm POC này

| Vấn đề | Triệu chứng | Cách xử lý |
|---|---|---|
| Phrase không nhận `String` | không compile / phrase bị lờ đi | dùng `AppEntity`/`AppEnum`, xem mục 4 |
| Giới hạn 10 shortcut | shortcut thứ 11 im lặng không xuất hiện | chọn lọc, phần còn lại để Shortcuts app |
| `requestConfirmation(result:)` deprecated | warning trên SDK 26 | dùng `requestConfirmation(conditions:actionName:dialog:)` |
| `ConfirmationActionName` | **không có** `.delete` / `.remove` | chỉ có `.add`, `.buy`, `.do`, `.send`… — xem `AppIntents.swiftinterface` |
| MainActor isolation | `perform()` gọi store bị lỗi isolation | đánh dấu `@MainActor` cho `perform()` và các static của indexer |
| Swift 6 + default MainActor | `main actor-isolated property … from a nonisolated context` trong `AppEntity.init` | khai báo model domain là `nonisolated struct` |
| Build tăng dần che lỗi Swift 6 | đổi `SWIFT_VERSION` sang 6.0 mà vẫn build pass | `rm -rf` DerivedData rồi clean build lại |
| `foregroundStyle` với ternary | `HierarchicalShapeStyle` vs `Color` không khớp kiểu | bọc `AnyShapeStyle(...)` cả hai nhánh |
| Search OR + substring | "air fryer" ra AirPods | AND toàn token + khớp đầu từ |
| CoreSpotlight non-Sendable | warning Sendable trong closure | `@preconcurrency import CoreSpotlight` |

Tra cứu API chính xác của SDK đang dùng:

```bash
grep -n "func requestConfirmation" "$(xcrun --sdk iphonesimulator --show-sdk-path)/System/Library/Frameworks/AppIntents.framework/Modules/AppIntents.swiftmodule/arm64-apple-ios-simulator.swiftinterface"
```

---

## 8. POC này cố tình KHÔNG làm

Cần cân nhắc khi lên production:

- **Không có App Intents Extension** — intent chạy trong process app. Nếu tách
  extension, phải đổi persistence sang App Group.
- **Không có interactive snippet** (iOS 26 `SnippetIntent`) — snippet ở đây là
  view tĩnh, không bấm được. Nút "+/−" ngay trong snippet Siri là bước nâng cấp
  tự nhiên tiếp theo.
- **Không có Widget / Control Center / Action Button** — cùng entity dùng lại
  được cho `WidgetConfigurationIntent` và `ControlWidget`.
- **Không auth, không giỏ hàng server-side** — intent giả định user đã đăng nhập.
  Dự án thật cần xử lý case chưa đăng nhập: `needsToContinueInForegroundError()`.
- **Không xử lý lỗi mạng** — intent thật cần timeout và dialog lỗi tử tế.
- **Chưa localize** — dialog và phrase đang hardcode tiếng Anh.

---

## 9. Build & test

```bash
xcodebuild -project test-intents.xcodeproj -scheme test-intents \
  -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 17 Pro' build
```

Kiểm tra strict concurrency thật sự (bỏ qua cache Swift 5):

```bash
rm -rf ~/Library/Developer/Xcode/DerivedData/test-intents-*
xcodebuild -project test-intents.xcodeproj -scheme test-intents \
  -configuration Release \
  -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 17 Pro' build
```

**Test intent nhanh nhất (không cần nói):** mở app **Shortcuts** → tìm "Very" →
cả 13 intent đều hiện, chạy được từng cái kèm tham số. Đây là cách debug chính —
nhanh hơn nói với Siri rất nhiều.

**Test Siri:** ⚠️ **iOS Simulator không có Siri.** Muốn thử bằng giọng nói thì
phải cài lên máy thật: cài app → **mở 1 lần** (để shortcut đăng ký) → "Hey Siri,
show my saved items on Very". Trên Simulator bạn vẫn kiểm tra được toàn bộ logic
intent qua app Shortcuts, chỉ không nghe/nói được.

**Test Spotlight:** vuốt xuống Home Screen → gõ "air fryer" hoặc "VRY-8842013".
Simulator đôi khi cần 1–2 phút để lên index.

**Xem log intent:**

```bash
xcrun simctl spawn booted log stream --predicate 'subsystem CONTAINS "com.apple.appintents"'
```
