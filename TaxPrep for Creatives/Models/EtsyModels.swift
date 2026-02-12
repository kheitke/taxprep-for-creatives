// EtsyModels.swift
// TaxPrep for Creatives
//
// Swift models matching the Etsy API v3 JSON structure.
// JSON uses snake_case keys; Swift uses camelCase.
// Use JSONDecoder.etsyDecoder / JSONEncoder.etsyEncoder for all encoding/decoding.

import Foundation

// MARK: - Decoder / Encoder helpers

extension JSONDecoder {
    /// Standard decoder for Etsy JSON (snake_case → camelCase).
    static var etsyDecoder: JSONDecoder {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }
}

extension JSONEncoder {
    /// Standard encoder for Etsy models (camelCase → snake_case).
    static var etsyEncoder: JSONEncoder {
        let e = JSONEncoder()
        e.keyEncodingStrategy = .convertToSnakeCase
        return e
    }
}

// MARK: - Money

/// Monetary value as returned by the Etsy API.
/// `amount` is stored in the smallest currency unit (cents for USD).
struct Money: Codable, Hashable {
    let amount: Int         // e.g. 3500 = $35.00
    let divisor: Int        // typically 100
    let currencyCode: String

    var doubleValue: Double {
        guard divisor > 0 else { return 0 }
        return Double(amount) / Double(divisor)
    }

    var formatted: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currencyCode
        return formatter.string(from: NSNumber(value: doubleValue)) ?? "$0.00"
    }

    static let zero = Money(amount: 0, divisor: 100, currencyCode: "USD")
}

// MARK: - TransactionVariation

struct TransactionVariation: Codable, Hashable {
    let formattedName: String
    let formattedValue: String
}

// MARK: - Transaction

struct Transaction: Codable, Identifiable, Hashable {
    let transactionId: Int
    let title: String
    let description: String
    let sellerUserId: Int
    let buyerUserId: Int
    let createTimestamp: Int    // Unix epoch seconds
    let paidTimestamp: Int?
    let shippedTimestamp: Int?
    let quantity: Int
    let listingId: Int
    let receiptId: Int
    let price: Money
    let shippingCost: Money
    let isDigital: Bool
    let listingImageId: Int?
    let currency: String
    let variations: [TransactionVariation]

    var id: Int { transactionId }

    var createDate: Date {
        Date(timeIntervalSince1970: TimeInterval(createTimestamp))
    }

    var lineTotal: Double {
        price.doubleValue * Double(quantity)
    }
}

// MARK: - Refund

struct Refund: Codable, Hashable {
    let amount: Money
    let createdTimestamp: Int
    let reason: String?
    let noteFromSeller: String?
    let userId: Int?
}

// MARK: - ReceiptStatus

enum ReceiptStatus: String, Codable, Hashable {
    case open, paid, completed, canceled
}

// MARK: - Receipt

struct Receipt: Codable, Identifiable, Hashable {
    let receiptId: Int
    let shopId: Int
    let buyerUserId: Int
    let buyerEmail: String
    let name: String            // buyer's full name
    let firstLine: String
    let secondLine: String?
    let city: String
    let state: String
    let zip: String
    let formattedAddress: String
    let countryIso: String
    let paymentMethod: String
    let sellerUserId: Int
    let createTimestamp: Int    // Unix epoch seconds
    let updateTimestamp: Int
    let isGift: Bool
    let giftMessage: String?
    let grandtotal: Money       // total charged to buyer (subtotal + shipping + tax)
    let subtotal: Money         // product subtotal only
    let totalPrice: Money       // subtotal + shipping (pre-tax)
    let totalShippingCost: Money
    let totalTaxCost: Money
    let totalVatCost: Money
    let discountAmt: Money
    let giftWrapPrice: Money
    let transactions: [Transaction]
    let refunds: [Refund]
    let status: ReceiptStatus

    var id: Int { receiptId }

    var createDate: Date {
        Date(timeIntervalSince1970: TimeInterval(createTimestamp))
    }

    var taxYear: Int {
        Calendar.current.component(.year, from: createDate)
    }

    /// Total refunded amount across all refunds on this receipt.
    var totalRefunded: Double {
        refunds.reduce(0.0) { $0 + $1.amount.doubleValue }
    }
}

// MARK: - TaxYearSummary

/// Computed Schedule C metrics for a given tax year.
/// This is a pure value type — not stored in SwiftData.
struct TaxYearSummary {
    let year: Int
    let receipts: [Receipt]

    // Etsy fee rates (as of 2024)
    private static let listingFeeRate: Double = 0.065       // 6.5% transaction fee
    private static let paymentProcessingRate: Double = 0.03  // 3.0% + $0.25 (using $0.20 simplification)
    private static let perTransactionFee: Double = 0.20

    var transactionCount: Int {
        receipts.flatMap(\.transactions).count
    }

    /// Sum of product subtotals (excludes tax and shipping).
    var productSubtotal: Double {
        receipts.reduce(0.0) { $0 + $1.subtotal.doubleValue }
    }

    /// Shipping revenue collected from buyers.
    var shippingIncome: Double {
        receipts.reduce(0.0) { $0 + $1.totalShippingCost.doubleValue }
    }

    /// Sales tax collected — this is a pass-through, NOT income.
    var salesTaxCollected: Double {
        receipts.reduce(0.0) { $0 + $1.totalTaxCost.doubleValue }
    }

    /// Estimated Etsy fees: listing fee + payment processing + per-transaction flat fee.
    var etsyFees: Double {
        receipts.flatMap(\.transactions).reduce(0.0) { total, tx in
            let lineTotal = tx.price.doubleValue * Double(tx.quantity)
            let listing = lineTotal * Self.listingFeeRate
            let payment = lineTotal * Self.paymentProcessingRate
            return total + listing + payment + Self.perTransactionFee
        }
    }

    /// Total refunds issued.
    var totalRefunds: Double {
        receipts.reduce(0.0) { $0 + $1.totalRefunded }
    }

    // MARK: Schedule C line items

    /// Schedule C Line 1: Gross receipts = product sales + shipping revenue.
    var scheduleC_grossIncome: Double {
        productSubtotal + shippingIncome
    }

    /// Schedule C Line 10: Commissions and fees = estimated Etsy fees.
    var scheduleC_commissions: Double { etsyFees }

    /// Net income after Etsy fees (before other deductions).
    var netIncome: Double {
        scheduleC_grossIncome - etsyFees - totalRefunds
    }
}

// MARK: - Listing data (for sample data loading)

/// Codable mirror of a listing entry in SampleData.json.
/// Maps directly from Etsy API v3 listing fields via convertFromSnakeCase.
struct ListingData: Codable, Identifiable {
    let listingId: Int
    let shopId: Int
    let title: String
    let description: String
    let price: Money
    /// Current stock quantity.
    let quantity: Int
    let isDigital: Bool
    /// Listing state: "active", "inactive", or "draft".
    let listingState: String
    /// ShopImageResolver-compatible image name strings (bundle://, asset://, https://).
    let imageNames: [String]
    let tags: [String]
    /// Future Etsy API field for the seller/owner user ID. Null in sample data.
    let ownerPersonId: Int?

    var id: Int { listingId }
}

// MARK: - Shop data (for sample data loading)

/// Codable mirror of a shop entry in SampleData.json.
/// Kept separate from EtsyShop (@Model) to avoid mixing Codable with SwiftData.
struct ShopData: Codable {
    let shopId: Int
    let shopName: String
    let title: String
    let welcomeMessage: String
    /// Lowercase `shopUrl` so JSONDecoder.etsyDecoder maps `shop_url` → `shopUrl`
    /// without needing custom CodingKeys.
    let shopUrl: String
    let iconImageName: String?
    let bannerImageName: String?
}

// MARK: - Bundle envelope

/// Wrapper for decoding SampleData.json (top-level keys: "receipts", "shops", "listings").
struct SampleDataEnvelope: Codable {
    let receipts: [Receipt]
    let shops: [ShopData]
    let listings: [ListingData]
}
