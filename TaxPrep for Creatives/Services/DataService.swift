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

    /// Loads sample receipts from the app bundle into SwiftData if the store is empty.
    /// Safe to call on every app launch — is a no-op if data already exists.
    @MainActor
    func loadSampleDataIfNeeded(context: ModelContext) async {
        // Check if we already have data
        let descriptor = FetchDescriptor<CachedReceipt>()
        let existingCount = (try? context.fetchCount(descriptor)) ?? 0
        guard existingCount == 0 else { return }

        isLoading = true
        defer { isLoading = false }

        do {
            let receipts = try loadReceiptsFromBundle()
            for receipt in receipts {
                let data = try JSONEncoder.etsyEncoder.encode(receipt)
                let cached = CachedReceipt(
                    receiptId: receipt.receiptId,
                    jsonData: data,
                    year: receipt.taxYear,
                    createTimestamp: receipt.createDate,
                    grandtotalCents: receipt.grandtotal.amount,
                    buyerName: receipt.name,
                    statusRaw: receipt.status.rawValue
                )
                context.insert(cached)
            }
            try context.save()
        } catch {
            errorMessage = "Failed to load sample data: \(error.localizedDescription)"
        }
    }

    // MARK: - Bundle loading

    private func loadReceiptsFromBundle() throws -> [Receipt] {
        guard let url = Bundle.main.url(forResource: "SampleData", withExtension: "json") else {
            throw DataServiceError.bundleFileNotFound
        }
        let data = try Data(contentsOf: url)
        let envelope = try JSONDecoder.etsyDecoder.decode(ReceiptEnvelope.self, from: data)
        return envelope.receipts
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
