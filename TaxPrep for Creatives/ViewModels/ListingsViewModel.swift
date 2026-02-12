// ListingsViewModel.swift
// TaxPrep for Creatives
//
// @Observable view model for the Listings tab.
// @Query lives in the View; this class receives the decoded array via update().

import Foundation
import Observation

@Observable
final class ListingsViewModel {
    /// All listings for the current shop (after shop + owner filter, sorted A–Z by title).
    var listings: [ListingData] = []

    /// When non-nil, only listings whose ownerPersonUUID matches are shown.
    var filterOwnerUUID: String? = nil

    /// Updates the listings array based on the current shop and owner filter.
    /// Call this from onChange(of: cachedListings) and onChange(of: filterOwnerUUID).
    func update(from cached: [CachedListing], shopId: Int?) {
        var filtered = cached
        if let shopId {
            filtered = filtered.filter { $0.shopId == shopId }
        }
        if let uuid = filterOwnerUUID {
            if uuid == "__unassigned__" {
                filtered = filtered.filter { $0.ownerPersonUUID == nil }
            } else {
                filtered = filtered.filter { $0.ownerPersonUUID == uuid }
            }
        }
        listings = filtered
            .compactMap { $0.toListing() }
            .sorted { $0.title.localizedCompare($1.title) == .orderedAscending }
    }

    /// Returns listings matching searchText (title or listing ID), or all listings if empty.
    func filtered(by searchText: String) -> [ListingData] {
        guard !searchText.isEmpty else { return listings }
        return listings.filter {
            $0.title.localizedCaseInsensitiveContains(searchText) ||
            String($0.listingId).contains(searchText)
        }
    }
}
