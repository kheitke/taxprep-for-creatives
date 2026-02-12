// ListingListView.swift
// TaxPrep for Creatives
//
// Main listings tab view. Shows all listings for the selected shop.
// Supports shop switching, search (by title or listing ID), and owner filter.
//
// Architecture note: @Query lives here (SwiftUI requirement).
// Bridge: onChange → viewModel.update() (same pattern as ReceiptListView).

import SwiftUI
import SwiftData

struct ListingListView: View {
    @Environment(ShopStore.self) private var shopStore
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \CachedListing.title) private var cachedListings: [CachedListing]
    @Query(sort: \Person.name) private var allPeople: [Person]

    @State private var viewModel = ListingsViewModel()
    @State private var dataService = DataService()
    @State private var searchText = ""
    @State private var showingShopSwitcher = false
    @State private var showingFilter = false

    private var selectedShopId: Int? { shopStore.selectedShop?.shopId }

    /// Listings for the current shop (before owner filter), used by ListingFilterSheet
    /// to determine which owners have listings.
    private var shopCachedListings: [CachedListing] {
        guard let shopId = selectedShopId else { return cachedListings }
        return cachedListings.filter { $0.shopId == shopId }
    }

    /// Displayed listings (shop + owner filter + search).
    private var displayedListings: [ListingData] {
        viewModel.filtered(by: searchText)
    }

    var body: some View {
        NavigationStack {
            Group {
                if dataService.isLoading {
                    ProgressView("Loading listings…")
                } else if displayedListings.isEmpty {
                    emptyState
                } else {
                    listContent
                }
            }
            .navigationTitle("Listings")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, prompt: "Title or listing ID")
            .toolbar { toolbarContent }
            .sheet(isPresented: $showingShopSwitcher) {
                ShopSwitcherSheet()
            }
            .sheet(isPresented: $showingFilter) {
                ListingFilterSheet(
                    filterOwnerUUID: Binding(
                        get: { viewModel.filterOwnerUUID },
                        set: { viewModel.filterOwnerUUID = $0 }
                    ),
                    cachedListings: shopCachedListings,
                    allPeople: allPeople
                )
            }
            .task {
                await dataService.loadSampleDataIfNeeded(context: modelContext)
            }
            .onChange(of: cachedListings) { _, _ in
                viewModel.update(from: cachedListings, shopId: selectedShopId)
            }
            .onChange(of: selectedShopId) { _, _ in
                viewModel.update(from: cachedListings, shopId: selectedShopId)
            }
            .onChange(of: viewModel.filterOwnerUUID) {
                viewModel.update(from: cachedListings, shopId: selectedShopId)
            }
            .onAppear {
                viewModel.update(from: cachedListings, shopId: selectedShopId)
            }
        }
    }

    // MARK: - List content

    private var listContent: some View {
        List {
            ForEach(displayedListings) { listing in
                if let cached = cachedListings.first(where: { $0.listingId == listing.listingId }) {
                    let owner = allPeople.first { $0.personUUID.uuidString == cached.ownerPersonUUID }
                    NavigationLink(destination: ListingDetailView(cached: cached)) {
                        ListingRowView(listing: listing, cached: cached, owner: owner)
                    }
                }
            }
        }
        .listStyle(.plain)
    }

    // MARK: - Empty state

    private var emptyState: some View {
        ContentUnavailableView {
            Label(
                searchText.isEmpty ? "No Listings" : "No Results",
                systemImage: searchText.isEmpty ? "tag" : "magnifyingglass"
            )
        } description: {
            if searchText.isEmpty {
                if shopStore.selectedShop == nil {
                    Text("Select a shop to view its listings.")
                } else if viewModel.filterOwnerUUID != nil {
                    Text("No listings match the current owner filter.")
                } else {
                    Text("No listings found for \(shopStore.selectedShop?.title ?? "this shop").")
                }
            } else {
                Text("No listings match \"\(searchText)\".")
            }
        }
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            Button {
                showingShopSwitcher = true
            } label: {
                VStack(spacing: 1) {
                    Text("Listings")
                        .font(.headline)
                        .foregroundStyle(.primary)
                    HStack(spacing: 3) {
                        Text(shopStore.selectedShop?.title ?? "No Shop")
                            .font(.caption2)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.caption2)
                    }
                    .foregroundStyle(.secondary)
                }
            }
        }

        ToolbarItem(placement: .topBarTrailing) {
            Button {
                showingFilter = true
            } label: {
                Image(systemName: viewModel.filterOwnerUUID != nil ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
            }
            .accessibilityLabel(viewModel.filterOwnerUUID != nil ? "Filter active" : "Filter by owner")
        }
    }
}
