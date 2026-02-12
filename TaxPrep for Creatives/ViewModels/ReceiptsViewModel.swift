// ReceiptsViewModel.swift
// TaxPrep for Creatives
//
// Manages the receipts list state: year filter, decoded receipts, and search.
// NOTE: @Query cannot live inside @Observable classes.
// Views use @Query to fetch CachedReceipt, then call update(from:availableYears:)
// via onChange(of:) to keep this view model in sync.

import Foundation
import Observation

@Observable
final class ReceiptsViewModel {
    /// Currently selected tax year for filtering.
    var selectedYear: Int = Calendar.current.component(.year, from: Date())

    /// All available tax years derived from cached data. Newest first.
    var availableYears: [Int] = []

    /// Decoded receipts for the selected year, sorted newest first.
    var receipts: [Receipt] = []

    /// Updates the receipts and available years from fresh SwiftData query results.
    /// Pass `shopId` to filter receipts to a specific shop; nil shows all shops.
    func update(from cached: [CachedReceipt], availableYears: [Int], shopId: Int? = nil) {
        self.availableYears = availableYears

        // Default to most recent year if selected year has no data
        if !availableYears.isEmpty && !availableYears.contains(selectedYear) {
            selectedYear = availableYears[0]
        }

        self.receipts = cached
            .filter { $0.year == selectedYear && (shopId == nil || $0.shopId == shopId) }
            .compactMap { $0.toReceipt() }
            .sorted { $0.createTimestamp > $1.createTimestamp }
    }

    /// Filtered receipts matching search query (buyer name or receipt ID).
    func filtered(by searchText: String) -> [Receipt] {
        guard !searchText.isEmpty else { return receipts }
        return receipts.filter {
            $0.name.localizedCaseInsensitiveContains(searchText) ||
            String($0.receiptId).contains(searchText)
        }
    }
}
