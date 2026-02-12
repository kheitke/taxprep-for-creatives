// CachedReceipt.swift
// TaxPrep for Creatives
//
// SwiftData model for persisting receipts locally.
// Only key scalar fields are stored as indexed columns (for fast @Query filtering).
// The full Receipt struct is stored as raw JSON in `jsonData` and decoded on demand.

import Foundation
import SwiftData

@Model
final class CachedReceipt {
    /// Unique Etsy receipt ID. Marked unique to prevent duplicate inserts.
    @Attribute(.unique) var receiptId: Int

    /// Full Receipt encoded as JSON using JSONEncoder.etsyEncoder (snake_case keys).
    var jsonData: Data

    /// Tax year extracted from createTimestamp, used for fast @Query filtering.
    var year: Int

    /// Order creation date, used for sorting.
    var createTimestamp: Date

    /// Order grand total in cents, available without decoding jsonData.
    var grandtotalCents: Int

    /// Buyer display name, available without decoding jsonData.
    var buyerName: String

    /// Order status string, available without decoding jsonData.
    var statusRaw: String

    /// Etsy shop ID this receipt belongs to. Indexed via @Index macro for fast filtering by shop.
    var shopId: Int

    init(
        receiptId: Int,
        jsonData: Data,
        year: Int,
        createTimestamp: Date,
        grandtotalCents: Int,
        buyerName: String,
        statusRaw: String,
        shopId: Int
    ) {
        self.receiptId = receiptId
        self.jsonData = jsonData
        self.year = year
        self.createTimestamp = createTimestamp
        self.grandtotalCents = grandtotalCents
        self.buyerName = buyerName
        self.statusRaw = statusRaw
        self.shopId = shopId
    }

    /// Decode the full Receipt struct from stored JSON.
    /// Returns nil if JSON is malformed (should not happen in normal operation).
    func toReceipt() -> Receipt? {
        try? JSONDecoder.etsyDecoder.decode(Receipt.self, from: jsonData)
    }

    /// Convenience: grand total as a Double for display.
    var grandtotalFormatted: String {
        let value = Double(grandtotalCents) / 100.0
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "USD"
        return formatter.string(from: NSNumber(value: value)) ?? "$0.00"
    }
}
