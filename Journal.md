# TaxPrep for Creatives — Engineering Journal

## The Big Picture

Imagine you sell handmade watercolor prints on Etsy. You've had a decent year — 50 orders, a few hundred dollars a month in sales. April rolls around and your accountant asks: "So what were your gross sales? What did Etsy charge you in fees? How much shipping did you collect?" And you're staring at the Etsy dashboard thinking... where do I even find this?

That's who we built this for. TaxPrep for Creatives is a no-nonsense iPhone app that pulls your Etsy order history, organizes it by tax year, and hands you the exact numbers you need for Schedule C — the form sole proprietors use to report business income. Think of it as a translator between "Etsy seller dashboard" and "IRS paperwork."

No accountant degree required. No spreadsheet skills needed. Just your tax numbers, clearly labeled, ready to hand off.

---

## Architecture Deep Dive

Think of the app like a well-run diner kitchen.

**The menu** (Etsy's data) comes in as JSON — a big list of receipts with buyer info, line items, prices, fees.

**The prep cook** (`DataService`) reads the raw ingredients from the bundle, decodes them into Swift structs, and stores them in the refrigerator (`SwiftData`).

**The refrigerator** (`CachedReceipt` + SwiftData) keeps everything fresh and organized. Crucially, the fridge stores each receipt as a labeled container (with `year`, `createTimestamp`, `grandtotalCents` written on the lid) but the full contents are vacuum-sealed inside as JSON. This means SwiftData only needs to look at the labels to sort and filter — it doesn't have to crack open every container.

**The line cooks** (`ReceiptsViewModel`, `TaxSummaryViewModel`) take what's in the fridge and prep it for plating — filtering by year, computing tax totals.

**The plates** (SwiftUI Views) show the customer exactly what they ordered.

The elegant part: when we switch from sample data to the real Etsy API, only `DataService` changes. The refrigerator, line cooks, and plates are completely unaffected.

---

## The Codebase Map

```
Where to find what:

Receipt data types          → Models/EtsyModels.swift
SwiftData persistence       → Models/CachedReceipt.swift
Loading data + CSV export   → Services/DataService.swift
"What the list shows"       → ViewModels/ReceiptsViewModel.swift
"What the tax tab shows"    → ViewModels/TaxSummaryViewModel.swift
The three tabs              → Views/MainTabView.swift
Receipt list screen         → Views/Receipts/ReceiptListView.swift
Receipt detail screen       → Views/Receipts/ReceiptDetailView.swift
Tax summary grid            → Views/TaxSummary/TaxSummaryView.swift
Individual metric card      → Views/TaxSummary/SummaryCardView.swift
Settings screen             → Views/Settings/SettingsView.swift
Sample receipt data         → Resources/SampleData.json
```

---

## Tech Stack & Why

**SwiftUI** — We chose SwiftUI over UIKit because the app is inherently list-driven and data-reactive. SwiftUI's declarative style means "when data changes, update the UI" is baked in, not bolted on.

**SwiftData** — The modern replacement for Core Data. We're using it as a local cache: download receipts once, store them, filter fast. The `@Query` macro in views gives us live, automatically-updating lists without writing any observation boilerplate.

**`@Observable` (not `ObservableObject`)** — iOS 17+ introduced the `@Observable` macro that replaces `ObservableObject` + `@Published`. It's leaner — no need to mark every property with `@Published`; the compiler handles tracking automatically.

**Bundled JSON (for now)** — While Etsy's API approval is pending, we embedded 15 realistic sample receipts in `SampleData.json`. This lets us build and test the entire UI and all tax calculations without touching a network. When API approval comes through, only `DataService` needs to change.

**`snake_case` JSON with `.convertFromSnakeCase`** — Etsy's API returns `receipt_id`, `create_timestamp`, etc. Rather than writing `CodingKeys` enums for every model (10+ types × 10+ properties = 100+ lines of boilerplate), we just set `keyDecodingStrategy = .convertFromSnakeCase` on the decoder. One line replaces 100.

---

## The Journey

### Day 1: Laying the Foundation

**Starting point**: A completely blank Xcode project with boilerplate `ContentView` and `Item.swift` — the kind Xcode generates when you say "new SwiftData app."

**The plan**: Throw it all away and build the real thing. 15 files from scratch, in dependency order (models → services → view models → views → app entry point).

**First gotcha — `@Query` and MVVM don't mix naturally.**

The obvious instinct is to put `@Query` inside a view model:

```swift
// WRONG — this does not compile
@Observable class ReceiptsViewModel {
    @Query var receipts: [CachedReceipt]  // ❌ @Query needs a View
}
```

`@Query` is a SwiftUI property wrapper that only works inside a `View` or `Scene`. It hooks into SwiftUI's update cycle — something view models don't have access to.

The solution: `@Query` lives in the view. The view model gets updated via `onChange(of:)`. It's a small bridge:

```swift
// In the View:
@Query(sort: \CachedReceipt.createTimestamp, order: .reverse)
private var cachedReceipts: [CachedReceipt]

.onChange(of: cachedReceipts) { _, _ in
    viewModel.update(from: cachedReceipts, availableYears: availableYears)
}
```

This is the SwiftData + MVVM idiom. Once you know it, everything clicks.

---

**Second gotcha — `foregroundStyle(.accentColor)` vs `foregroundStyle(Color.accentColor)`**

This cost us one build cycle:

```swift
.foregroundStyle(.accentColor)  // ❌ Compiles only as Color shorthand, not ShapeStyle
.foregroundStyle(.accent)        // ❌ ShapeStyle has no member 'accent'
.foregroundStyle(Color.accentColor)  // ✅ Explicit Color type, works as ShapeStyle
```

The pattern `.secondary`, `.primary`, `.tertiary` work as `ShapeStyle` members. But `.accentColor` is a `Color` class property, not a `ShapeStyle` member. You have to say `Color.accentColor` explicitly.

Lesson: When `.something` doesn't compile in `foregroundStyle`, try being explicit about the type.

---

### The JSON Round-Trip Problem (a potential future bug)

Our architecture stores receipts in SwiftData as JSON blobs. This means the data goes:

```
SampleData.json (snake_case)
  → decode with JSONDecoder.etsyDecoder
  → Receipt struct (camelCase Swift)
  → encode with JSONEncoder.etsyEncoder
  → CachedReceipt.jsonData (snake_case again)
  → decode with JSONDecoder.etsyDecoder
  → Receipt struct (when detail view opens)
```

If you ever encode with a different strategy than you decode — say, you forget to use `etsyEncoder` when storing — you'll get silent failures. `CachedReceipt.toReceipt()` returns `nil` and the receipt just disappears from the list with no error.

**The fix**: We centralized both into static helpers in `EtsyModels.swift`:

```swift
extension JSONDecoder {
    static var etsyDecoder: JSONDecoder { ... }  // .convertFromSnakeCase
}
extension JSONEncoder {
    static var etsyEncoder: JSONEncoder { ... }  // .convertToSnakeCase
}
```

Use only these. Never create a raw `JSONDecoder()` for Etsy data.

---

### The CachedReceipt Design Choice

We could have mapped every Etsy field to a SwiftData column:

```swift
// The naive approach — don't do this
@Model class CachedReceipt {
    var receiptId: Int
    var buyerName: String
    var buyerEmail: String
    var grandtotal: Double
    var subtotal: Double
    var shippingCost: Double
    // ... 20 more fields
    // ... plus a relationship to @Model Transaction (another 15 fields)
    // ... plus a relationship to @Model Money (3 fields × every money field)
```

This would be 50+ SwiftData columns, complex relationships, and painful migrations every time Etsy adds a field to their API.

Instead, we took the JSON-blob approach:

```swift
@Model class CachedReceipt {
    @Attribute(.unique) var receiptId: Int
    var jsonData: Data           // The whole receipt, encoded as JSON
    var year: Int                // For fast @Query filtering
    var createTimestamp: Date    // For fast sorting
    var grandtotalCents: Int     // For list row display without decoding
    var buyerName: String        // For list row display without decoding
    var statusRaw: String        // For list row display without decoding
}
```

Only the columns we actually filter or sort on are indexed. Everything else is in the blob. When someone taps a receipt to see the detail, we decode the blob then. This is the "decode on demand" pattern — fast list, rich detail.

---

## Engineer's Wisdom

**1. The "decode on demand" pattern**

Don't decode everything upfront. The list view only needs `buyerName`, `grandtotalCents`, and `year` to render each row. We store those as indexed columns. The full receipt (with 5 transactions, each with variations) only gets decoded when the user taps a row. This keeps `@Query` fast.

**2. One source of truth for JSON strategy**

Any codebase that reads/writes JSON in multiple places will drift. We solved this by making the encoder and decoder strategy decisions once, in one place (`EtsyModels.swift`), and using the static helpers everywhere. If Etsy ever changed their key convention, there's exactly one place to fix it.

**3. View models should be thin**

Our view models don't do I/O. They don't hold `ModelContext`. They don't know SwiftData exists. They receive arrays of decoded `Receipt` structs from the view layer and compute derived state. This makes them trivially testable:

```swift
let vm = TaxSummaryViewModel()
vm.update(receipts: mockReceipts, availableYears: [2024])
XCTAssertEqual(vm.summary?.scheduleC_grossIncome, 350.00)
```

No mock databases. No async setup. Just pure function calls.

**4. The `@Attribute(.unique)` insurance policy**

We put `@Attribute(.unique)` on `CachedReceipt.receiptId`. This means if `DataService.loadSampleDataIfNeeded` somehow gets called twice (due to a race condition, a bug, whatever), SwiftData will throw on the second insert rather than silently creating duplicates. The outer `try/catch` in `DataService` catches this gracefully.

---

## If I Were Starting Over...

**1. I'd add a `Transferable` conformance to export receipts as a file attachment**, not just a raw string. `ShareLink(item: csvString)` works but presents the share sheet for plain text. Exporting as a `.csv` file attachment (via `FileTransferRepresentation`) would let users save directly to Files, which is more professional for a tax tool.

**2. I'd keep a "last fetched" timestamp** in `UserDefaults` to show users when their data was last synced. Right now there's no indication of data freshness.

**3. I'd design the `DataService` as a protocol from day one**, making it easy to inject a mock in tests. The current `DataService` is a concrete `@Observable` class — it works, but a `DataServiceProtocol` would make unit testing views cleaner.

**4. For the Etsy fee calculation** — our estimate (6.5% + 3% + $0.20) is a good approximation, but Etsy's actual fees vary by shop location, currency, and whether you have a subscription. When we switch to the real API, we should pull the actual fee data from Etsy's payment ledger endpoint (`/v3/application/shops/{shop_id}/payment-account/ledger-entries`) instead of estimating.

---

## What's Next

- [ ] Etsy OAuth 2.0 authentication (when API approval comes through)
- [ ] Real Etsy API integration (`EtsyAPIClient.swift`)
- [ ] Expense tracking (manual entry for non-Etsy business expenses)
- [ ] PDF report generation (printable Schedule C summary)
- [ ] Year-over-year comparison chart
- [ ] Quarterly estimated tax calculator
