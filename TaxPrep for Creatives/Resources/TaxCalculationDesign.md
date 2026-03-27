# Tax Calculation Engine — Design Document

## Overview

This document describes how TaxPrep for Creatives computes Schedule C (Form 1040) tax figures for Etsy sellers. The core calculation lives in `TaxYearSummary`, a pure value type that takes an array of `Receipt` objects for a given year and derives every metric from them — no side effects, no persistence, no network calls.

The fundamental operation is: **filter receipts by year → traverse each receipt's transactions → accumulate line items into Schedule C buckets.**

---

## Data Flow

```
SwiftData (@Query)         Pure Computation           UI
┌────────────────┐     ┌─────────────────────┐    ┌──────────────┐
│ CachedReceipt  │ ──▶ │  TaxYearSummary     │ ──▶│ SummaryCards │
│ (JSON blob)    │     │  (value type)        │    │ CSV Export   │
└────────────────┘     └─────────────────────┘    └──────────────┘
        │                        ▲
        ▼                        │
  Decode via              Constructed per
  etsyDecoder             selected year
```

1. `CachedReceipt` stores each receipt as a JSON blob plus scalar fields for filtering (year, shopId).
2. Views decode the blob back into `Receipt` structs on demand.
3. `TaxSummaryViewModel.update(receipts:availableYears:)` filters by the selected year, then constructs a `TaxYearSummary`.
4. `TaxYearSummary` is a struct with computed properties — all math happens here.

---

## The Receipt → Transaction Hierarchy

Each Etsy order creates one **Receipt**. A receipt contains one or more **Transactions** (line items) and zero or more **Refunds**.

```
Receipt
├── receiptId, shopId, createTimestamp
├── subtotal          ← sum of product prices (no tax, no shipping)
├── totalShippingCost ← shipping charged to buyer
├── totalTaxCost      ← sales tax collected
├── grandtotal        ← subtotal + shipping + tax
├── status            ← open | paid | completed | canceled
├── transactions[]
│   ├── Transaction
│   │   ├── price     ← unit price (Money)
│   │   ├── quantity  ← how many units
│   │   └── lineTotal = price × quantity
│   └── Transaction ...
└── refunds[]
    ├── Refund
    │   ├── amount    ← refunded amount (Money)
    │   └── reason
    └── Refund ...
```

The `Money` type stores amounts in the smallest currency unit (cents for USD) with a `divisor` field. All arithmetic uses `doubleValue` (= amount / divisor).

---

## Traversal Algorithm

### Step 1: Filter by Year

```swift
let yearReceipts = receipts.filter { $0.taxYear == selectedYear }
```

`taxYear` is derived from `createTimestamp` via `Calendar.current.component(.year, from:)`.

### Step 2: Aggregate Receipt-Level Totals

These are simple sums across all receipts for the year:

| Metric | Formula | Source Field |
|--------|---------|-------------|
| **Product Subtotal** | `Σ receipt.subtotal` | `Receipt.subtotal` |
| **Shipping Income** | `Σ receipt.totalShippingCost` | `Receipt.totalShippingCost` |
| **Sales Tax Collected** | `Σ receipt.totalTaxCost` | `Receipt.totalTaxCost` |
| **Total Refunds** | `Σ receipt.refunds[].amount` | `Refund.amount` |

### Step 3: Compute Estimated Etsy Fees (Transaction-Level)

This is the only calculation that must drill into individual transactions:

```
For each receipt:
  For each transaction in receipt.transactions:
    lineTotal = transaction.price × transaction.quantity

    listingFee        = lineTotal × 6.5%
    paymentProcessing = lineTotal × 3.0%
    flatFee           = $0.20

    transactionFees   = listingFee + paymentProcessing + flatFee

etsyFees = Σ all transactionFees
```

This is an **estimate**. Actual Etsy fees are slightly more complex (see the Limitations section below).

### Step 4: Derive Schedule C Line Items

| Schedule C Line | App Field | Formula |
|----------------|-----------|---------|
| **Line 1** — Gross Receipts | `scheduleC_grossIncome` | `productSubtotal + shippingIncome` |
| **Line 10** — Commissions & Fees | `scheduleC_commissions` | `etsyFees` (estimated) |
| **Net Income** (pre-other-deductions) | `netIncome` | `grossIncome − etsyFees − totalRefunds` |

---

## How Each Category Works

### Income: Product Sales

Product sales are the bread and butter. The `subtotal` field on each receipt represents the sum of (price × quantity) across all transactions in that order, excluding shipping and tax.

```
Receipt.subtotal = Σ (transaction.price × transaction.quantity)
```

This maps directly to the **product revenue** component of Schedule C Line 1.

### Income: Shipping Revenue

When an Etsy seller charges for shipping, the buyer pays it and Etsy passes it through to the seller. Shipping revenue is **taxable income** to the seller — it goes on Schedule C Line 1 alongside product sales.

```
Receipt.totalShippingCost = what the buyer paid for shipping
```

If the seller offers "free shipping," this field is $0.00 and the shipping cost is effectively absorbed into the product price (or eaten as a margin loss). Either way, the app reports exactly what Etsy says the buyer paid.

**Seller-paid shipping costs** (the actual postage the seller buys from USPS/UPS/FedEx) are a *separate deduction* — Schedule C Line 18 (Office Expenses) or a custom line. The app does **not** currently track seller-paid shipping because the Etsy API receipts don't include the seller's actual postage cost. The receipt's `totalShippingCost` is what the *buyer* paid, not what the *seller* spent. This is a future enhancement (see Roadmap).

### Not Income: Sales Tax

Sales tax collected from buyers is a **pass-through** — it belongs to the state, not the seller. Etsy collects and remits sales tax automatically in marketplace facilitator states. The app tracks it for transparency but explicitly marks it as NOT income.

```
Receipt.totalTaxCost = sales tax collected (pass-through to state)
```

This amount must **never** be included in gross income. The app displays it in its own card with the label "(NOT your income)."

### Expenses: Etsy Fees (Estimated)

Etsy charges sellers a constellation of fees. The app estimates them per-transaction:

| Fee Component | Rate | Basis | Notes |
|--------------|------|-------|-------|
| **Transaction fee** | 6.5% | `price × quantity` | Charged on every sale |
| **Payment processing** | 3.0% | `price × quantity` | Etsy Payments processing |
| **Per-transaction flat fee** | $0.20 | Per transaction | Fixed regardless of amount |

The calculation traverses `receipt.transactions[]` rather than using receipt-level totals because:
- The flat $0.20 fee is **per transaction**, not per receipt. A receipt with 3 line items incurs 3 × $0.20 = $0.60 in flat fees.
- Percentage fees are based on the transaction's `price × quantity`, not the receipt subtotal (though these should be equivalent in practice).

**What's missing from the estimate:**
- **Listing fee** ($0.20 per listing published) — not tied to a receipt/transaction, so not available from the receipts API.
- **Offsite Ads fee** (12–15% on sales attributed to Etsy's advertising) — not indicated in the receipt data.
- **Shipping label costs** — when sellers buy postage through Etsy, this is deducted from their payment. Not present in receipt data.
- **Etsy Plus subscription** ($10/month) — not tied to transactions.
- **Currency conversion fees** (2.5%) — applies to international sellers; not modeled.
- **Regulatory operating fees** — vary by region; not modeled.

These fees map to **Schedule C Line 10 (Commissions and Fees)**.

### Refunds

Refunds reduce the seller's income. They are tracked at the receipt level as an array of `Refund` objects, each with an `amount` and `reason`.

```swift
totalRefunds = Σ receipt.refunds[].amount.doubleValue
```

**How refunds affect the calculation:**

```
netIncome = grossIncome − etsyFees − totalRefunds
```

Key behaviors:
- A **full refund** on a receipt makes that order's contribution to net income go negative (because fees were still charged on the original sale but the revenue is returned).
- A **partial refund** reduces income proportionally.
- Refunds are **not** year-aware internally — the app attributes refunds to the receipt's creation year. If an order was placed in December 2024 but refunded in January 2025, the refund still reduces 2024 income because it's stored on the 2024 receipt. This matches how the Etsy API returns the data.

**Open question for future versions:** Should the fee estimate be reduced when a refund occurs? Currently, fees are calculated on the original transaction amounts even if the order was fully refunded. In reality, Etsy refunds their transaction fee but keeps the payment processing fee. This nuance is not yet modeled.

### Discounts

The `Receipt.discountAmt` field captures any coupon or sale discount applied to the order. Currently this field is **read but not used** in tax calculations because:
- The `subtotal` field already reflects the discounted price (it's what the buyer actually paid for products).
- Discounts don't create a separate tax event — they simply lower the sale price.

### Gift Wrapping

`Receipt.giftWrapPrice` is income if charged. Currently not broken out separately — it's included in the `subtotal` by Etsy.

### VAT

`Receipt.totalVatCost` tracks VAT for international orders. Like sales tax, this is a pass-through in most cases. Not currently broken out in the summary but available in the data model.

---

## Worked Example

Consider a receipt with two transactions:

```
Receipt #3001007
├── Transaction A: "Custom Portrait" — $45.00 × 1
├── Transaction B: "Frame Add-On"   — $15.00 × 2
├── Shipping: $8.00
├── Sales Tax: $5.85
├── Refund: $15.00 (one frame damaged)
└── Status: completed
```

**Step 1 — Product Subtotal:**
```
$45.00 + ($15.00 × 2) = $75.00
```

**Step 2 — Shipping Income:**
```
$8.00
```

**Step 3 — Gross Income (Schedule C Line 1):**
```
$75.00 + $8.00 = $83.00
```

**Step 4 — Estimated Etsy Fees:**
```
Transaction A: $45.00 × 6.5% + $45.00 × 3.0% + $0.20 = $4.475
Transaction B: $30.00 × 6.5% + $30.00 × 3.0% + $0.20 = $3.05
Total fees: $7.525
```

**Step 5 — Net Income:**
```
$83.00 − $7.525 − $15.00 = $60.475
```

**Not income:** $5.85 sales tax (pass-through).

---

## Code Location Reference

| Component | File | Key Lines |
|-----------|------|-----------|
| Fee rate constants | `EtsyModels.swift` | `TaxYearSummary` lines 167–169 |
| Product subtotal | `EtsyModels.swift` | `productSubtotal` computed property |
| Shipping income | `EtsyModels.swift` | `shippingIncome` computed property |
| Sales tax | `EtsyModels.swift` | `salesTaxCollected` computed property |
| Fee estimation | `EtsyModels.swift` | `etsyFees` computed property (traverses transactions) |
| Refund total | `EtsyModels.swift` | `totalRefunds` computed property |
| Schedule C gross | `EtsyModels.swift` | `scheduleC_grossIncome` |
| Net income | `EtsyModels.swift` | `netIncome` |
| CSV export | `DataService.swift` | `buildCSV(from:year:)` |
| Unit tests | `TaxYearSummaryTests.swift` | 11 test cases covering each metric |

---

## Schedule C Mapping Summary

```
┌─────────────────────────────────────────────────────────┐
│                    SCHEDULE C (Form 1040)                │
│                                                         │
│  Part I — Income                                        │
│  ┌─────────────────────────────────────────────────┐    │
│  │ Line 1: Gross receipts                          │    │
│  │         = productSubtotal + shippingIncome      │    │
│  │                                                 │    │
│  │ Line 2: Returns and allowances                  │    │
│  │         = totalRefunds  ← (future breakout)     │    │
│  │                                                 │    │
│  │ Line 7: Gross income = Line 1 − Line 2          │    │
│  └─────────────────────────────────────────────────┘    │
│                                                         │
│  Part II — Expenses                                     │
│  ┌─────────────────────────────────────────────────┐    │
│  │ Line 10: Commissions and fees                   │    │
│  │          = etsyFees (estimated)                  │    │
│  │                                                 │    │
│  │ Line 18: Office expenses (future)               │    │
│  │          = shipping labels, packaging            │    │
│  │                                                 │    │
│  │ Line 22: Supplies (future)                      │    │
│  │          = materials, tools                      │    │
│  │                                                 │    │
│  │ Line 25: Utilities (future)                     │    │
│  │          = internet, studio utilities            │    │
│  └─────────────────────────────────────────────────┘    │
│                                                         │
│  NOT on Schedule C:                                     │
│  • Sales tax collected (pass-through, not income)       │
│  • VAT collected (pass-through)                         │
│                                                         │
│  Line 31: Net profit = Gross income − Total expenses    │
│           ≈ netIncome (our estimate)                    │
└─────────────────────────────────────────────────────────┘
```

---

## Current Limitations & Future Roadmap

### Limitations (v1 — Sample Data Only)

1. **Fees are estimated.** Actual Etsy fees may differ due to Offsite Ads, listing fees, Etsy Plus, and regional regulatory fees. The app should always display a disclaimer.

2. **Refunds don't reduce fee estimates.** In reality, Etsy refunds the transaction fee (6.5%) on refunded orders but retains the payment processing fee (3.0% + $0.25). We currently compute fees on original amounts regardless of refunds.

3. **No seller-side costs.** The Etsy receipts API tells us what buyers paid, not what sellers spent. Actual postage costs, packaging materials, and COGS are not tracked.

4. **Refund year attribution.** Refunds are attributed to the receipt's creation year. Cross-year refunds (order in Dec, refund in Jan) may need IRS-specific handling depending on the seller's accounting method (cash vs. accrual).

5. **Canceled orders.** Receipts with `status: canceled` are included in the traversal. They should arguably be excluded or handled differently depending on whether any payment was processed.

### Roadmap (Post-API Approval)

1. **Real Etsy fees via API.** The Etsy API v3 `getShopPaymentAccountLedgerEntries` endpoint provides actual fee amounts. Replace estimated fees with real data.

2. **Seller-paid shipping.** Track postage purchased through Etsy Shipping Labels via the `getShopShippingLabels` endpoint. Map to Schedule C Line 18.

3. **Offsite Ads tracking.** The `getShopReceiptTransactionsByListing` endpoint can indicate if a sale came from an Etsy ad. Track the 12–15% ad fee separately.

4. **Multi-currency support.** Convert international sales to USD using the exchange rate at time of sale. Currently all amounts assumed USD.

5. **Expense tracking module.** Allow sellers to manually log non-Etsy expenses (materials, studio rent, equipment) for a complete Schedule C.

6. **1099-K reconciliation.** Compare app totals against the 1099-K that Etsy issues to sellers, highlighting any discrepancies.
