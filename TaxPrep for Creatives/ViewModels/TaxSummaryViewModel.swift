// TaxSummaryViewModel.swift
// TaxPrep for Creatives
//
// Manages the tax summary state: selected year and computed Schedule C metrics.

import Foundation
import Observation

@Observable
final class TaxSummaryViewModel {
    /// Currently selected tax year for the summary.
    var selectedYear: Int = Calendar.current.component(.year, from: Date())

    /// Computed Schedule C summary for the selected year. Nil until data loads.
    var summary: TaxYearSummary?

    /// Available years for the picker. Newest first.
    var availableYears: [Int] = []

    /// Recomputes the summary from decoded receipts and updates available years.
    func update(receipts: [Receipt], availableYears: [Int]) {
        self.availableYears = availableYears

        // Default to most recent year if current selection is not available
        if !availableYears.isEmpty && !availableYears.contains(selectedYear) {
            selectedYear = availableYears[0]
        }

        let yearReceipts = receipts.filter { $0.taxYear == selectedYear }
        summary = TaxYearSummary(year: selectedYear, receipts: yearReceipts)
    }
}
