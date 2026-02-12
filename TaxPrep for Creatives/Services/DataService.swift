// DataService.swift
// TaxPrep for Creatives
//
// Handles loading sample data from the app bundle and caching it in SwiftData.
// Also provides CSV export functionality.
//
// JSON encoding/decoding pipeline:
//   SampleData.json (snake_case) → JSONDecoder.etsyDecoder → Receipt structs
//   Receipt structs → JSONEncoder.etsyEncoder → CachedReceipt.jsonData (snake_case)
//   CachedReceipt.jsonData → JSONDecoder.etsyDecoder → Receipt structs (on demand)

import Foundation
import SwiftData
import Observation

@Observable
final class DataService {
    private(set) var isLoading = false
    private(set) var errorMessage: String?

    // MARK: - Load sample data

    /// Loads sample shops and receipts from the app bundle into SwiftData if empty.
    /// Safe to call on every app launch — each section is a no-op if data already exists.
    @MainActor
    func loadSampleDataIfNeeded(context: ModelContext) async {
        isLoading = true
        defer { isLoading = false }

        do {
            let envelope = try loadEnvelopeFromBundle()

            // Upsert shops by shopId — updates existing records so JSON changes
            // (e.g. new image URLs) propagate without requiring a store wipe.
            let existingShops = (try? context.fetch(FetchDescriptor<EtsyShop>())) ?? []
            let shopById = Dictionary(uniqueKeysWithValues: existingShops.map { ($0.shopId, $0) })

            for shopData in envelope.shops {
                if let existing = shopById[shopData.shopId] {
                    // Update mutable Etsy API fields; preserve local fields (owner, collaborators)
                    existing.shopName       = shopData.shopName
                    existing.title          = shopData.title
                    existing.welcomeMessage = shopData.welcomeMessage
                    existing.shopUrl        = shopData.shopUrl
                    existing.iconImageName  = shopData.iconImageName
                    existing.bannerImageName = shopData.bannerImageName
                } else {
                    let shop = EtsyShop(
                        shopId: shopData.shopId,
                        shopName: shopData.shopName,
                        title: shopData.title,
                        welcomeMessage: shopData.welcomeMessage,
                        shopUrl: shopData.shopUrl,
                        iconImageName: shopData.iconImageName,
                        bannerImageName: shopData.bannerImageName
                    )
                    context.insert(shop)
                }
            }

            // Load receipts if none exist yet
            let receiptCount = (try? context.fetchCount(FetchDescriptor<CachedReceipt>())) ?? 0
            if receiptCount == 0 {
                for receipt in envelope.receipts {
                    let data = try JSONEncoder.etsyEncoder.encode(receipt)
                    let cached = CachedReceipt(
                        receiptId: receipt.receiptId,
                        jsonData: data,
                        year: receipt.taxYear,
                        createTimestamp: receipt.createDate,
                        grandtotalCents: receipt.grandtotal.amount,
                        buyerName: receipt.name,
                        statusRaw: receipt.status.rawValue,
                        shopId: receipt.shopId
                    )
                    context.insert(cached)
                }
            }

            try context.save()
        } catch {
            errorMessage = "Failed to load sample data: \(error.localizedDescription)"
        }
    }

    // MARK: - Bundle loading

    private func loadEnvelopeFromBundle() throws -> SampleDataEnvelope {
        guard let url = Bundle.main.url(forResource: "SampleData", withExtension: "json") else {
            throw DataServiceError.bundleFileNotFound
        }
        let data = try Data(contentsOf: url)
        return try JSONDecoder.etsyDecoder.decode(SampleDataEnvelope.self, from: data)
    }

    // MARK: - CSV Export

    /// Builds a CSV string from an array of receipts suitable for sharing or saving.
    func buildCSV(from receipts: [Receipt], year: Int) -> String {
        let dateFormatter = DateFormatter()
        dateFormatter.dateStyle = .short
        dateFormatter.timeStyle = .none

        let header = "Date,Order ID,Buyer Name,Status,Subtotal,Shipping,Sales Tax,Grand Total,Est. Etsy Fees,Net Income"

        let rows = receipts.map { receipt -> String in
            let summary = TaxYearSummary(year: receipt.taxYear, receipts: [receipt])
            let date = dateFormatter.string(from: receipt.createDate)
            let buyerName = receipt.name.replacingOccurrences(of: ",", with: " ")

            return [
                date,
                String(receipt.receiptId),
                "\"\(buyerName)\"",
                receipt.status.rawValue,
                String(format: "%.2f", receipt.subtotal.doubleValue),
                String(format: "%.2f", receipt.totalShippingCost.doubleValue),
                String(format: "%.2f", receipt.totalTaxCost.doubleValue),
                String(format: "%.2f", receipt.grandtotal.doubleValue),
                String(format: "%.2f", summary.etsyFees),
                String(format: "%.2f", summary.netIncome)
            ].joined(separator: ",")
        }

        return ([header] + rows).joined(separator: "\n")
    }

    // MARK: - Errors

    enum DataServiceError: LocalizedError {
        case bundleFileNotFound

        var errorDescription: String? {
            switch self {
            case .bundleFileNotFound:
                return "SampleData.json was not found in the app bundle."
            }
        }
    }
}
