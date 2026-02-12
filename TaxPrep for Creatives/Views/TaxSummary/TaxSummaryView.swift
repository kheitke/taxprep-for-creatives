// TaxSummaryView.swift
// TaxPrep for Creatives
//
// Schedule C tax summary for a selected year.
// Displays gross income, fees, net income, and other metrics in a card grid.

import SwiftUI
import SwiftData

struct TaxSummaryView: View {
    @Query private var cachedReceipts: [CachedReceipt]
    @Environment(ShopStore.self) private var shopStore
    @State private var viewModel = TaxSummaryViewModel()
    @State private var dataService = DataService()
    @State private var showingShopSwitcher = false

    private var selectedShopId: Int? { shopStore.selectedShop?.shopId }

    private var availableYears: [Int] {
        Array(Set(
            cachedReceipts
                .filter { selectedShopId == nil || $0.shopId == selectedShopId }
                .map(\.year)
        )).sorted(by: >)
    }

    private var allReceipts: [Receipt] {
        cachedReceipts
            .filter { selectedShopId == nil || $0.shopId == selectedShopId }
            .compactMap { $0.toReceipt() }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    if let summary = viewModel.summary {
                        // Schedule C info banner
                        scheduleCBanner

                        // Summary cards grid
                        LazyVGrid(
                            columns: [GridItem(.flexible()), GridItem(.flexible())],
                            spacing: 12
                        ) {
                            SummaryCardView(
                                title: "Gross Income",
                                subtitle: "Schedule C, Line 1\nSales + shipping revenue",
                                value: summary.scheduleC_grossIncome.currencyFormatted,
                                systemImage: "chart.line.uptrend.xyaxis"
                            )

                            SummaryCardView(
                                title: "Etsy Fees",
                                subtitle: "Schedule C, Line 10\n6.5% + 3% + $0.20/item (est.)",
                                value: summary.scheduleC_commissions.currencyFormatted,
                                isSubtraction: true,
                                systemImage: "percent"
                            )

                            SummaryCardView(
                                title: "Net Income",
                                subtitle: "Gross minus estimated fees",
                                value: summary.netIncome.currencyFormatted,
                                isHighlighted: true,
                                systemImage: "checkmark.seal.fill"
                            )

                            SummaryCardView(
                                title: "Sales Tax",
                                subtitle: "Collected on behalf of buyers\n(NOT your income)",
                                value: summary.salesTaxCollected.currencyFormatted,
                                systemImage: "building.columns.fill"
                            )

                            SummaryCardView(
                                title: "Shipping Revenue",
                                subtitle: "Included in gross income",
                                value: summary.shippingIncome.currencyFormatted,
                                systemImage: "shippingbox.fill"
                            )

                            SummaryCardView(
                                title: "Transactions",
                                subtitle: "\(summary.transactionCount) line items across \(summary.receipts.count) orders",
                                value: "\(summary.transactionCount)",
                                systemImage: "list.number"
                            )
                        }

                        // Export button
                        exportButton(summary: summary)

                        // Disclaimer
                        disclaimer
                    } else {
                        emptyStateView
                    }
                }
                .padding()
            }
            .navigationTitle("Tax Summary")
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Button { showingShopSwitcher = true } label: {
                        VStack(spacing: 1) {
                            Text("Tax Summary")
                                .font(.headline)
                                .foregroundStyle(.primary)
                            HStack(spacing: 3) {
                                Text(shopStore.selectedShop?.title ?? "No Shop")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                Image(systemName: "chevron.up.chevron.down")
                                    .font(.system(size: 8, weight: .semibold))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    yearPickerMenu
                }
            }
            .sheet(isPresented: $showingShopSwitcher) {
                ShopSwitcherSheet()
            }
        }
        .onChange(of: cachedReceipts) { _, _ in
            viewModel.update(receipts: allReceipts, availableYears: availableYears)
        }
        .onChange(of: viewModel.selectedYear) {
            viewModel.update(receipts: allReceipts, availableYears: availableYears)
        }
        .onChange(of: selectedShopId) { _, _ in
            viewModel.update(receipts: allReceipts, availableYears: availableYears)
        }
        .onAppear {
            viewModel.update(receipts: allReceipts, availableYears: availableYears)
        }
    }

    // MARK: - Subviews

    private var scheduleCBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "doc.text.fill")
                .font(.title3)
                .foregroundStyle(Color.accentColor)
            VStack(alignment: .leading, spacing: 2) {
                Text("Schedule C Summary — \(viewModel.selectedYear, format: .number.grouping(.never))")
                    .font(.subheadline.bold())
                Text("For sole proprietors filing Form 1040")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding()
        .background(Color.accentColor.opacity(0.07))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func exportButton(summary: TaxYearSummary) -> some View {
        let csvContent = dataService.buildCSV(
            from: summary.receipts,
            year: summary.year
        )
        return ShareLink(
            item: csvContent,
            preview: SharePreview(
                "Etsy \(summary.year, format: .number.grouping(.never)) Tax Summary.csv",
                icon: Image(systemName: "doc.text")
            )
        ) {
            Label("Export \(summary.year, format: .number.grouping(.never)) as CSV", systemImage: "square.and.arrow.up")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
    }

    private var disclaimer: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label("Important Disclaimer", systemImage: "exclamationmark.triangle.fill")
                .font(.caption.bold())
                .foregroundStyle(.orange)
            Text("These figures are estimates based on Etsy's published fee structure. Actual fees may differ. Sales tax collected is a pass-through and is NOT your income. Always verify with your official Etsy payment statements and consult a tax professional.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding()
        .background(Color.orange.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private var emptyStateView: some View {
        ContentUnavailableView(
            "No Data for \(viewModel.selectedYear, format: .number.grouping(.never))",
            systemImage: "chart.bar.doc.horizontal",
            description: Text("No receipts found for this tax year.")
        )
        .padding(.top, 60)
    }

    private var yearPickerMenu: some View {
        Menu {
            Picker("Tax Year", selection: $viewModel.selectedYear) {
                ForEach(availableYears, id: \.self) { year in
                    Text(String(year)).tag(year)
                }
            }
        } label: {
            Label(String(viewModel.selectedYear), systemImage: "calendar")
        }
    }
}

// MARK: - Double formatting helper

private extension Double {
    var currencyFormatted: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "USD"
        return formatter.string(from: NSNumber(value: self)) ?? "$0.00"
    }
}

// MARK: - Preview

#Preview {
    TaxSummaryView()
        .modelContainer(for: CachedReceipt.self, inMemory: true)
}
