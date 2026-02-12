// ReceiptListView.swift
// TaxPrep for Creatives
//
// Main receipt list with tax year filter, search, and CSV export.
// @Query fetches CachedReceipt directly from SwiftData.
// onChange bridges SwiftData updates into the ReceiptsViewModel.

import SwiftUI
import SwiftData

struct ReceiptListView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(ShopStore.self) private var shopStore

    // SwiftData query — fetches all cached receipts, newest first
    @Query(sort: \CachedReceipt.createTimestamp, order: .reverse)
    private var cachedReceipts: [CachedReceipt]

    @State private var viewModel = ReceiptsViewModel()
    @State private var dataService = DataService()
    @State private var searchText = ""
    @State private var showingShopSwitcher = false

    private var selectedShopId: Int? { shopStore.selectedShop?.shopId }

    private var availableYears: [Int] {
        Array(Set(
            cachedReceipts
                .filter { selectedShopId == nil || $0.shopId == selectedShopId }
                .map(\.year)
        )).sorted(by: >)
    }

    private var displayedReceipts: [Receipt] {
        viewModel.filtered(by: searchText)
    }

    var body: some View {
        Group {
            if dataService.isLoading {
                loadingView
            } else if displayedReceipts.isEmpty && !dataService.isLoading {
                emptyStateView
            } else {
                receiptList
            }
        }
        .navigationTitle("Receipts")
        .searchable(text: $searchText, prompt: "Search by name or order ID")
        .toolbar {
            ToolbarItem(placement: .principal) {
                Button { showingShopSwitcher = true } label: {
                    VStack(spacing: 1) {
                        Text("Receipts")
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
            ToolbarItemGroup(placement: .topBarTrailing) {
                yearPickerButton
                shareButton
            }
        }
        .sheet(isPresented: $showingShopSwitcher) {
            ShopSwitcherSheet()
        }
        .task {
            // Load sample data on first launch (no-op if already loaded)
            await dataService.loadSampleDataIfNeeded(context: modelContext)
        }
        .onChange(of: cachedReceipts) { _, _ in
            viewModel.update(from: cachedReceipts, availableYears: availableYears, shopId: selectedShopId)
        }
        .onChange(of: viewModel.selectedYear) {
            viewModel.update(from: cachedReceipts, availableYears: availableYears, shopId: selectedShopId)
        }
        .onChange(of: selectedShopId) { _, _ in
            viewModel.update(from: cachedReceipts, availableYears: availableYears, shopId: selectedShopId)
        }
        .onAppear {
            viewModel.update(from: cachedReceipts, availableYears: availableYears, shopId: selectedShopId)
        }
        .alert("Error", isPresented: .constant(dataService.errorMessage != nil)) {
            Button("OK") {}
        } message: {
            Text(dataService.errorMessage ?? "")
        }
    }

    // MARK: - Subviews

    private var receiptList: some View {
        List(displayedReceipts) { receipt in
            NavigationLink(value: receipt) {
                ReceiptRowView(receipt: receipt)
            }
        }
        .listStyle(.plain)
        .navigationDestination(for: Receipt.self) { receipt in
            ReceiptDetailView(receipt: receipt)
        }
    }

    private var loadingView: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text("Loading receipts...")
                .foregroundStyle(.secondary)
        }
    }

    private var emptyStateView: some View {
        ContentUnavailableView(
            "No Receipts",
            systemImage: "tray",
            description: Text(searchText.isEmpty
                ? "No receipts found for \(viewModel.selectedYear, format: .number.grouping(.never))."
                : "No results for \"\(searchText)\".")
        )
    }

    private var yearPickerButton: some View {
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

    private var shareButton: some View {
        let csvContent = dataService.buildCSV(from: viewModel.receipts, year: viewModel.selectedYear)
        return ShareLink(
            item: csvContent,
            preview: SharePreview(
                "Etsy Receipts \(viewModel.selectedYear, format: .number.grouping(.never)).csv",
                icon: Image(systemName: "doc.text")
            )
        ) {
            Label("Export CSV", systemImage: "square.and.arrow.up")
        }
    }
}

// MARK: - Receipt Row

struct ReceiptRowView: View {
    let receipt: Receipt

    var body: some View {
        HStack(spacing: 12) {
            // Left: date circle
            VStack(spacing: 2) {
                Text(receipt.createDate, format: .dateTime.month(.abbreviated))
                    .font(.caption2.bold())
                    .foregroundStyle(.secondary)
                Text(receipt.createDate, format: .dateTime.day())
                    .font(.title3.bold())
            }
            .frame(width: 40)

            // Middle: buyer name and items
            VStack(alignment: .leading, spacing: 3) {
                Text(receipt.name)
                    .font(.subheadline.bold())
                    .lineLimit(1)
                Text(receipt.transactions.map(\.title).joined(separator: ", "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                if receipt.isGift {
                    Label("Gift", systemImage: "gift.fill")
                        .font(.caption2)
                        .foregroundStyle(.pink)
                }
            }

            Spacer()

            // Right: amount and status
            VStack(alignment: .trailing, spacing: 3) {
                Text(receipt.grandtotal.formatted)
                    .font(.subheadline.bold())
                Text(receipt.status.rawValue.capitalized)
                    .font(.caption2)
                    .foregroundStyle(statusColor(receipt.status))
            }
        }
        .padding(.vertical, 4)
    }

    private func statusColor(_ status: ReceiptStatus) -> Color {
        switch status {
        case .completed: return .green
        case .paid:      return .blue
        case .open:      return .orange
        case .canceled:  return .gray
        }
    }
}

// MARK: - Preview

#Preview {
    NavigationStack {
        ReceiptListView()
    }
    .modelContainer(for: CachedReceipt.self, inMemory: true)
}
