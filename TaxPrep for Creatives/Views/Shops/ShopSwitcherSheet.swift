// ShopSwitcherSheet.swift
// TaxPrep for Creatives
//
// Compact sheet for switching the active shop.
// Presented when the user taps the shop name subtitle in Receipts or Tax Summary.

import SwiftUI
import SwiftData
import UIKit

struct ShopSwitcherSheet: View {
    @Query(sort: \EtsyShop.createdAt) private var shops: [EtsyShop]
    @Environment(ShopStore.self) private var shopStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(shops) { shop in
                Button {
                    shopStore.select(shop)
                    dismiss()
                } label: {
                    HStack(spacing: 12) {
                        shopIcon(shop)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(shop.title)
                                .font(.body.weight(.medium))
                                .foregroundStyle(.primary)
                            Text("@\(shop.shopName)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if shop.shopId == shopStore.selectedShop?.shopId {
                            Image(systemName: "checkmark")
                                .foregroundStyle(Color.accentColor)
                                .font(.subheadline.bold())
                        }
                    }
                }
            }
            .listStyle(.plain)
            .navigationTitle("Switch Shop")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func shopIcon(_ shop: EtsyShop) -> some View {
        Group {
            if let uiImage = ShopImageResolver.resolve(shop.iconImageName) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
            } else {
                Color(.systemGray5)
                    .overlay {
                        Image(systemName: "storefront")
                            .font(.system(size: 20))
                            .foregroundStyle(.secondary)
                    }
            }
        }
        .frame(width: 44, height: 44)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}
