// MainTabView.swift
// TaxPrep for Creatives
//
// Root tab view with three tabs: Receipts, Tax Summary, and Settings.
// Uses the iOS 18 Tab API.

import SwiftUI
import SwiftData

struct MainTabView: View {
    @Environment(ShopStore.self) private var shopStore
    @Query(sort: \EtsyShop.createdAt) private var shops: [EtsyShop]

    var body: some View {
        TabView {
            Tab("Shops", systemImage: "storefront") {
                ShopsView()
            }

            Tab("Receipts", systemImage: "list.bullet.rectangle.portrait") {
                NavigationStack {
                    ReceiptListView()
                }
            }

            Tab("Listings", systemImage: "tag") {
                ListingListView()
            }

            Tab("Tax Summary", systemImage: "chart.bar.doc.horizontal") {
                TaxSummaryView()
            }

            Tab("People", systemImage: "person.2") {
                NavigationStack {
                    PeopleListView()
                }
            }

            Tab("Settings", systemImage: "gear") {
                SettingsView()
            }
        }
        .onAppear {
            shopStore.restoreSelection(from: shops)
        }
        .onChange(of: shops) { _, newShops in
            shopStore.restoreSelection(from: newShops)
        }
    }
}

// MARK: - Preview

#Preview {
    MainTabView()
        .modelContainer(for: [CachedReceipt.self, CachedListing.self, EtsyShop.self, Person.self], inMemory: true)
        .environment(ShopStore())
}
