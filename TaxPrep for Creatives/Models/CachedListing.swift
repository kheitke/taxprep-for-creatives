// CachedListing.swift
// TaxPrep for Creatives
//
// SwiftData model for persisting listings locally.
// Only key scalar fields are stored as columns (for fast @Query filtering).
// The full ListingData struct is stored as raw JSON in `jsonData` and decoded on demand.

import Foundation
import SwiftData

@Model
final class CachedListing {
    /// Unique Etsy listing ID. Marked unique to prevent duplicate inserts.
    @Attribute(.unique) var listingId: Int

    /// Full ListingData encoded as JSON using JSONEncoder.etsyEncoder (snake_case keys).
    var jsonData: Data

    /// Etsy shop ID this listing belongs to. Used for shop filtering.
    var shopId: Int

    /// Listing title, available without decoding jsonData.
    var title: String

    /// Unit price in cents, available without decoding jsonData.
    var priceCents: Int

    /// Stock quantity, available without decoding jsonData.
    var quantity: Int

    /// Whether this is a digital product, available without decoding jsonData.
    var isDigital: Bool

    /// Listing state string ("active", "inactive", "draft"), available without decoding.
    var listingStateRaw: String

    /// First image name from imageNames array, for thumbnail display without decoding.
    var primaryImageName: String?

    /// UUID string of the assigned owner (Person.personUUID.uuidString).
    /// This is the only local field — never overwritten during upsert from JSON.
    var ownerPersonUUID: String?

    init(
        listingId: Int,
        jsonData: Data,
        shopId: Int,
        title: String,
        priceCents: Int,
        quantity: Int,
        isDigital: Bool,
        listingStateRaw: String,
        primaryImageName: String?
    ) {
        self.listingId        = listingId
        self.jsonData         = jsonData
        self.shopId           = shopId
        self.title            = title
        self.priceCents       = priceCents
        self.quantity         = quantity
        self.isDigital        = isDigital
        self.listingStateRaw  = listingStateRaw
        self.primaryImageName = primaryImageName
        self.ownerPersonUUID  = nil
    }

    /// Decode the full ListingData struct from stored JSON.
    /// Returns nil if JSON is malformed (should not happen in normal operation).
    func toListing() -> ListingData? {
        try? JSONDecoder.etsyDecoder.decode(ListingData.self, from: jsonData)
    }

    /// Convenience: formatted price for display.
    var priceFormatted: String {
        let value = Double(priceCents) / 100.0
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "USD"
        return formatter.string(from: NSNumber(value: value)) ?? "$0.00"
    }
}
