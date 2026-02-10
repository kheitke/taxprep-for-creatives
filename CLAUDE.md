# TaxPrep for Creatives — Project Memory

## What This App Does

Helps Etsy sellers organize their transaction data for Schedule C tax filing. Users can view orders, see tax year summaries, and export their data to CSV for their accountant.

## Architecture

- **Pattern**: MVVM with SwiftUI + SwiftData
- **iOS Target**: iOS 18+
- **UI**: SwiftUI only (no UIKit)
- **Data**: Bundled JSON sample data → SwiftData cache → Views via `@Query`

## Project Structure

```
TaxPrep for Creatives/
├── Models/
│   ├── EtsyModels.swift       — Codable structs (Receipt, Transaction, Money, TaxYearSummary)
│   └── CachedReceipt.swift    — SwiftData @Model (persists receipts as JSON blob)
├── Services/
│   └── DataService.swift      — Bundle JSON loader, SwiftData upsert, CSV export
├── ViewModels/
│   ├── ReceiptsViewModel.swift    — Year filter, decoded receipts list
│   └── TaxSummaryViewModel.swift  — Schedule C computed metrics
├── Views/
│   ├── MainTabView.swift
│   ├── Receipts/
│   │   ├── ReceiptListView.swift    — @Query + search + year picker + CSV share
│   │   └── ReceiptDetailView.swift  — Full order detail
│   ├── TaxSummary/
│   │   ├── TaxSummaryView.swift     — Schedule C cards grid
│   │   └── SummaryCardView.swift   — Reusable metric card
│   └── Settings/
│       └── SettingsView.swift       — Year preference, cache management
└── Resources/
    └── SampleData.json    — 15 sample receipts (10×2024, 5×2025)
```

## Key Conventions

### JSON Key Strategy (critical — must be consistent)
- `SampleData.json` uses `snake_case`
- Use `JSONDecoder.etsyDecoder` everywhere (converts `snake_case` → `camelCase`)
- Use `JSONEncoder.etsyEncoder` everywhere (converts `camelCase` → `snake_case`)
- Both helpers are defined in `EtsyModels.swift`

### SwiftData + MVVM Rule
- **`@Query` belongs in Views only** — never inside `@Observable` view models
- Bridge: Views use `onChange(of: cachedReceipts)` to call `viewModel.update(...)`
- `CachedReceipt` stores full receipt as `jsonData: Data` (JSON blob) + key scalar fields for fast filtering

### Etsy Fee Calculation (estimate)
```
etsyFees = Σ per transaction:
  (price × qty × 6.5%)   ← listing/transaction fee
  + (price × qty × 3.0%) ← payment processing
  + $0.20                 ← per-transaction flat fee
```

### Schedule C Mapping
| Schedule C Line | Field |
|---|---|
| Line 1 (Gross receipts) | `productSubtotal + shippingIncome` |
| Line 10 (Commissions/fees) | estimated `etsyFees` |
| Not income | `salesTaxCollected` (pass-through) |

## Current Data Source

**Mock only** — `SampleData.json` bundled in the app. Real Etsy API integration pending API approval.

When Etsy API is approved:
1. Implement OAuth 2.0 in `Services/` (a new `AuthService.swift`)
2. Create `EtsyAPIClient.swift` to fetch real receipts
3. `DataService.loadSampleDataIfNeeded` → replace with `DataService.fetchAndCacheReceipts`
4. The rest of the app remains unchanged (it reads from SwiftData regardless of source)

## Build & Run

1. Open `TaxPrep for Creatives.xcodeproj` in Xcode
2. Select simulator or device
3. Build & run — sample data loads automatically on first launch
4. To reset: Settings tab → "Clear All Cached Data"

## Gotchas

- Deleting app from simulator clears SwiftData store (data reloads from bundle on next launch — this is intentional)
- `SummaryCardView` uses `Color.accentColor` (not `.accent` or `.accentColor` as ShapeStyle) for `foregroundStyle` — use `Color.accentColor` explicitly
- `TaxYearSummary.netIncome` subtracts refunds — a receipt with a full refund may show negative net income, which is correct
