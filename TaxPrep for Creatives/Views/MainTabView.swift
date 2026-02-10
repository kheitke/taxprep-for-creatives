// MainTabView.swift
// TaxPrep for Creatives
//
// Root tab view with three tabs: Receipts, Tax Summary, and Settings.
// Uses the iOS 18 Tab API.

import SwiftUI
import SwiftData

struct MainTabView: View {
    var body: some View {
        TabView {
            Tab("Receipts", systemImage: "list.bullet.rectangle.portrait") {
                NavigationStack {
                    ReceiptListView()
                }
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
    }
}

// MARK: - Preview

#Preview {
    MainTabView()
        .modelContainer(for: CachedReceipt.self, inMemory: true)
}
