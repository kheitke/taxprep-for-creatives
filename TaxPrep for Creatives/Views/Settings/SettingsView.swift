// SettingsView.swift
// TaxPrep for Creatives
//
// App settings: default tax year preference, data management, and legal disclaimers.

import SwiftUI
import SwiftData

struct SettingsView: View {
    @AppStorage("defaultTaxYear") private var defaultTaxYear: Int = Calendar.current.component(.year, from: Date())
    @Query private var cachedReceipts: [CachedReceipt]
    @Query private var cachedListings: [CachedListing]
    @Query private var shops: [EtsyShop]
    @Query private var financialAccounts: [FinancialAccount]
    @Environment(\.modelContext) private var modelContext
    @Environment(ShopStore.self) private var shopStore
    @State private var showingClearConfirmation = false

    private var availableYears: [Int] {
        Array(Set(cachedReceipts.map(\.year))).sorted(by: >)
    }

    private var dataRange: String {
        guard !cachedReceipts.isEmpty else { return "No data" }
        let sorted = cachedReceipts.sorted { $0.createTimestamp < $1.createTimestamp }
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        let earliest = formatter.string(from: sorted.first!.createTimestamp)
        let latest = formatter.string(from: sorted.last!.createTimestamp)
        return "\(earliest) – \(latest)"
    }

    var body: some View {
        NavigationStack {
            Form {
                // MARK: Current Shop
                if let shop = shopStore.selectedShop {
                    Section {
                        LabeledContent("Active Shop", value: shop.title)
                        LabeledContent("Shop Handle", value: "@\(shop.shopName)")
                        if shops.count > 1 {
                            LabeledContent("Total Shops", value: "\(shops.count)")
                        }
                    } header: {
                        Text("Current Shop")
                    } footer: {
                        Text("Switch shops from the Receipts or Tax Summary tabs, or from the Shops tab.")
                    }
                }

                // MARK: Tax Year
                Section {
                    if !availableYears.isEmpty {
                        Picker("Default Tax Year", selection: $defaultTaxYear) {
                            ForEach(availableYears, id: \.self) { year in
                                Text(String(year)).tag(year)
                            }
                        }
                    } else {
                        Text("No data loaded yet")
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Tax Year")
                } footer: {
                    Text("This sets the default year shown when you open the app.")
                }

                // MARK: Data
                Section {
                    LabeledContent("Cached Receipts", value: "\(cachedReceipts.count)")
                    LabeledContent("Date Range", value: dataRange)
                    LabeledContent("Years Available", value: availableYears.map(String.init).joined(separator: ", "))

                    Button(role: .destructive) {
                        showingClearConfirmation = true
                    } label: {
                        Label("Clear All Data", systemImage: "trash")
                    }
                } header: {
                    Text("Data")
                } footer: {
                    Text("Clearing the cache removes all locally stored receipts and shops. The app will reload sample data on next launch.")
                }

                // MARK: Etsy Fees
                Section {
                    LabeledContent("Listing/Transaction Fee", value: "6.5%")
                    LabeledContent("Payment Processing", value: "3.0%")
                    LabeledContent("Per-Transaction Flat Fee", value: "$0.20")
                } header: {
                    Text("Etsy Fee Structure (2024–2025)")
                } footer: {
                    Text("Fee rates are estimates based on Etsy's published schedule. Actual fees may vary by shop location and promotional pricing.")
                }

                // MARK: About
                Section {
                    LabeledContent("Version", value: appVersion)
                    LabeledContent("Data Source", value: "Sample data (mock)")
                    Link("Etsy Fee Information", destination: URL(string: "https://www.etsy.com/legal/fees")!)
                } header: {
                    Text("About")
                }

                // MARK: Disclaimer
                Section {
                    Text("TaxPrep for Creatives is an organizational tool, not tax advice. Always verify your figures with official Etsy payment statements and consult a qualified tax professional before filing.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } header: {
                    Label("Legal Disclaimer", systemImage: "exclamationmark.shield.fill")
                        .foregroundStyle(.orange)
                }
            }
            .navigationTitle("Settings")
            .confirmationDialog(
                "Clear All Data?",
                isPresented: $showingClearConfirmation,
                titleVisibility: .visible
            ) {
                Button("Clear Data", role: .destructive) {
                    clearAllData()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This will remove all \(cachedReceipts.count) cached receipts and \(shops.count) shops. Sample data will reload automatically on next launch.")
            }
        }
    }

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    private func clearAllData() {
        for receipt in cachedReceipts {
            modelContext.delete(receipt)
        }
        for listing in cachedListings {
            modelContext.delete(listing)
        }
        for account in financialAccounts {
            modelContext.delete(account)
        }
        for shop in shops {
            modelContext.delete(shop)
        }
        shopStore.selectedShop = nil
        try? modelContext.save()
    }
}

// MARK: - Preview

#Preview {
    SettingsView()
        .modelContainer(for: [CachedReceipt.self, CachedListing.self, EtsyShop.self, Person.self, FinancialAccount.self], inMemory: true)
        .environment(ShopStore())
}
