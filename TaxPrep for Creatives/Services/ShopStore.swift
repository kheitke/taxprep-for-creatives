// ShopStore.swift
// TaxPrep for Creatives
//
// Observable global state for the currently selected Etsy shop.
// Persists the selected shopId across launches via UserDefaults.
// (Note: @AppStorage cannot be used as a stored property in @Observable classes.)
//
// Injected into the SwiftUI environment from TaxPrep_for_CreativesApp:
//   .environment(shopStore)
//
// Consumed in views with:
//   @Environment(ShopStore.self) private var shopStore

import Foundation
import Observation

@Observable
final class ShopStore {
    /// The currently active shop. Nil only before shops load on first launch.
    var selectedShop: EtsyShop?

    // MARK: - Persistence

    private let selectedShopIdKey = "selectedShopId"

    private var persistedShopId: Int {
        get { UserDefaults.standard.integer(forKey: selectedShopIdKey) }
        set { UserDefaults.standard.set(newValue, forKey: selectedShopIdKey) }
    }

    // MARK: - Selection

    /// Restores the previously selected shop from UserDefaults, or falls back to
    /// the first shop in the list. Called from MainTabView once shops are available.
    func restoreSelection(from shops: [EtsyShop]) {
        guard !shops.isEmpty else { return }
        // If already selected (e.g. called multiple times), don't override
        if selectedShop != nil { return }
        let savedId = persistedShopId
        if let match = shops.first(where: { $0.shopId == savedId }) {
            selectedShop = match
        } else {
            selectedShop = shops.first
        }
    }

    /// Selects a shop and persists the choice.
    func select(_ shop: EtsyShop) {
        selectedShop = shop
        persistedShopId = shop.shopId
    }
}
