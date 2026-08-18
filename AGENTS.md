# AGENTS.md — port tầng App Intents từ repo này sang dự án khác

> **Nếu bạn là agent đang làm việc ở MỘT DỰ ÁN KHÁC và được trỏ tới đây:**
> repo này là **tài liệu tham chiếu, không phải nơi để sửa**. Đừng chỉnh file nào
> trong đây. Đừng `ls` hay đọc các file khác — file này tự chứa. Copy code bằng
> `cp` (xem Bước 1), **không** đọc rồi viết lại: `Intents/` là ~8k token và chép
> tay dễ sai API.
>
> Ngân sách đọc: file này ~1.8k token. Cả repo ~20k. Đừng tiêu 20k cho việc 1.8k
> giải quyết được.

File này **tự chứa**: đủ để làm việc mà không cần đọc `README.md` (~6k token)
hay source (~13k token). Chỉ mở thêm khi phần "Khi nào cần đọc thêm" nói vậy.

## Repo này là gì

POC SwiftUI (iOS 26, Swift 6) demo App Intents / Siri / Spotlight cho app
e-commerce tên **Very**. Dữ liệu mock JSON. Thứ đáng port là `Intents/` +
`Spotlight/`; UI trong `Views/` là POC, bỏ đi.

13 intent, 3 AppEntity, 2 AppEnum, 10 câu lệnh Siri, Spotlight index
products + orders.

## Kiến trúc — 1 đoạn

`Intents/` định nghĩa 2 protocol; app conform vào chúng. Chiều phụ thuộc đảo
ngược, nên `Intents/` **không tham chiếu type nào của app**. Port = viết 2
adapter, không sửa intent nào.

```
Intents/  ──định nghĩa──►  ShopIntentsDataSource + ShopIntentsRouter
                                      ▲
App của bạn  ──conform────────────────┘
```

## Port trong 3 bước

### Bước 1 — copy

```
Intents/*.swift        (trừ PortingExample.swift — chỉ để đọc, chứa type giả lập)
Spotlight/*.swift
Models/Product.swift   ← DTO của tầng intent, KHÔNG phải model domain của bạn
Models/Order.swift
Components/SharedComponents.swift   ← chỉ nếu dùng IntentSnippets.swift
```

Không copy: `Views/`, `Store/`, `Resources/`, `test_intentsApp.swift`.

Sau bước này dự án **compile ngay** (chưa cần adapter — `IntentEnvironment` dùng
placeholder trả rỗng + `assertionFailure` ở debug).

### Bước 2 — implement 2 protocol

Đây là **toàn bộ** bề mặt tiếp xúc. Không cần mở file nào để biết:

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
protocol ShopIntentsRouter {          // chỉ cần cho 4 intent openAppWhenRun = true
    func showSavedItems()
    func showBasket()
    func showOrders()
    func showProduct(id: String)
    func showOrder(id: String)
    func showSearch(term: String)
}
```

Adapter map model thật → `Product` / `Order` (2 struct DTO đã copy ở bước 1).
Bắt lỗi ngay trong adapter, trả rỗng — intent không cần biết fetch có thể fail.

```swift
@MainActor
final class MyShopAdapter: ShopIntentsDataSource {
    private func map(_ item: MyItem) -> Product {
        Product(id: item.sku, name: item.title, brand: item.vendor,
                category: item.dept, price: item.price, colour: "",
                symbol: "shippingbox.fill", summary: item.blurb,
                rating: item.stars, inStock: item.available, keywords: [])
    }
    var products: [Product] { get async { ((try? await api.all()) ?? []).map(map) } }
    // …
}
```

### Bước 3 — wiring, đúng 1 dòng

```swift
@main
struct MyApp: App {
    init() {
        IntentEnvironment.install(shop: MyShopAdapter(), router: MyRouter())
    }
}
```

**Phải ở `App.init()` hoặc `didFinishLaunching`, KHÔNG ở `.task` của View** —
hệ thống có thể khởi động app ở background chỉ để chạy intent, view không bao
giờ xuất hiện.

## Ràng buộc phải biết trước khi code

| Ràng buộc | Hệ quả |
|---|---|
| **Phrase chỉ nhận `AppEntity`/`AppEnum`, KHÔNG nhận `String`** | Không thể có "search Very for X" trong 1 câu. Dùng `ProductEntity` (1 câu) hoặc `String` + hỏi lại (2 lượt) |
| **Tối đa 10 AppShortcut / app** | Repo đang dùng đủ 10. Thêm là phải bớt |
| **Mọi phrase phải chứa `\(.applicationName)`** | Tên lấy từ `INFOPLIST_KEY_CFBundleDisplayName` |
| **`AppShortcutsProvider` chỉ được 1 / app** | Merge với cái sẵn có nếu dự án đã có |
| **iOS Simulator KHÔNG có Siri** | Test giọng nói phải dùng máy thật. Simulator: test qua app Shortcuts |
| **App phải mở 1 lần sau khi cài** | Shortcut mới đăng ký |
| **Deployment target iOS 18** | Chỉ vì `requestConfirmation(conditions:actionName:dialog:)`. Hạ xuống iOS 16 được nếu đổi 2 chỗ gọi nó sang `requestConfirmation(result:)` (deprecated) |
| **`AppEntity.id` phải ỔN ĐỊNH giữa các phiên** | Shortcuts lưu ID; UUID sinh mới mỗi lần fetch → shortcut user tạo hỏng im lặng |
| **Không cần entitlement** | App Intents ≠ SiriKit |

## ⚠️ Dự án modular (SPM / framework) — lỗi im lặng hay gặp nhất

Bước build `ExtractAppIntentsMetadata` **chỉ quét source của app target**. Intent
nằm trong package/framework sẽ compile sạch, link sạch, nhưng **không vào
metadata** → Shortcuts app không thấy gì, không lỗi, không cảnh báo.

Chẩn đoán trên app đã build:

```bash
python3 -c "import json,sys;d=json.load(open(sys.argv[1]));print({k:len(d[k]) for k in ['actions','entities','enums','queries','autoShortcuts']})" \
  /path/to/YourApp.app/Metadata.appintents/extract.actionsdata
```

Toàn số 0 hoặc không có thư mục `Metadata.appintents` → đúng bệnh này.
(POC này build ra: actions 13, entities 3, enums 2, queries 3, autoShortcuts 10.)

Sửa bằng `AppIntentsPackage` (iOS 17+):

```swift
// trong MỖI package chứa intent
public struct CheckoutFeaturePackage: AppIntentsPackage {}

// trong app target — gom tất cả lại
struct MyAppPackage: AppIntentsPackage {
    static var includedPackages: [any AppIntentsPackage.Type] {
        [CheckoutFeaturePackage.self, CatalogueFeaturePackage.self]
    }
}
```

Kèm theo:
- Intent / entity / `AppShortcutsProvider` trong package phải `public`
- Vẫn **chỉ 1 `AppShortcutsProvider` cho cả app** — nhiều package mỗi cái một
  provider thì chỉ 1 cái ăn. Gom phrase về 1 chỗ (tối đa 10)
- Sau khi sửa: **xoá app khỏi máy**, cài lại, mở 1 lần. Metadata cũ bị cache

## Bẫy Swift 6 (repo bật strict concurrency + default MainActor)

```swift
nonisolated struct Product: ... // BẮT BUỘC. Nếu không:
// error: main actor-isolated property 'total' can not be referenced
//        from a nonisolated context   (trong AppEntity.init)

@MainActor func perform() async throws -> ...  // hợp lệ: yêu cầu protocol là
                                               // nonisolated async, caller hop

@preconcurrency import CoreSpotlight  // CSSearchableIndex chưa Sendable
```

Đổi `SWIFT_VERSION` sang 6.0 mà build vẫn pass → **cache Swift 5 đang lừa bạn**.
`rm -rf` DerivedData rồi build lại.

## Chuỗi hardcode phải đổi

```bash
grep -rn "GBP\|com\.huyparody\|on Very" Intents/ Spotlight/
```

- currency `GBP` (7 file) → currency thật
- domain identifier `com.huyparody.very.products` / `.orders` → bundle id của bạn
- activity type `com.huyparody.very.viewProduct` / `viewOrder`
- chuỗi "on Very" trong dialog lỗi và `parameterSummary`
- `ProductCategory` — 12 case hardcode. Nếu department lấy từ server thì phải
  đổi sang `AppEntity`, đánh đổi: mất khả năng nói category thẳng trong phrase

## Quyết định POC đã chọn hộ — cân nhắc lại

- `formattedBasketTotal` trả `String` từ data source → trộn presentation vào
  data layer. Có localization thì nên đổi.
- `IntentSnippets.swift` vẽ ảnh bằng SF Symbol. Dự án thật dùng URL ảnh, mà
  `AsyncImage` **không đáng tin trong snippet Siri** (vòng đời ngắn, hiện ô
  trống). Hoặc bỏ file này tự viết, hoặc prefetch thành `Data`.
- Adapter nuốt lỗi thành kết quả rỗng. Muốn dialog lỗi riêng thì sửa ở adapter.
- Spotlight: POC xoá + index lại toàn bộ mỗi lần mở app. Catalogue thật phải
  index theo lô / tăng dần. **Đăng xuất phải xoá index**, nếu không đơn hàng
  lộ sang phiên người khác.

## Khi nào cần đọc thêm

| Cần gì | Mở file | ~token |
|---|---|---|
| Contract chính xác + placeholder | `Intents/IntentEnvironment.swift` | 1k |
| Adapter mẫu cho codebase khác hẳn (compile được) | `Intents/PortingExample.swift` | 1.5k |
| Sửa/thêm câu lệnh Siri | `Intents/VeryShortcuts.swift` | 0.8k |
| Luồng hội thoại nhiều lượt | `Intents/ShoppingAssistantIntent.swift` | 1k |
| Sơ đồ luồng, lý giải thiết kế, checklist đầy đủ | `README.md` mục 3 và 6 | 6k |

Ngân sách nhỏ: chỉ cần file này + `PortingExample.swift` là đủ để viết adapter.
