// ShopsView.swift
// TaxPrep for Creatives
//
// Lists all shops. Tapping a row selects the shop AND navigates to ShopDetailView.
// The active shop shows a checkmark indicator.

import SwiftUI
import SwiftData
import UIKit

struct ShopsView: View {
    @Query(sort: \EtsyShop.createdAt) private var shops: [EtsyShop]
    @Environment(ShopStore.self) private var shopStore
    @State private var isAddingNew = false
    @State private var navigationPath = NavigationPath()

    var body: some View {
        NavigationStack(path: $navigationPath) {
            Group {
                if shops.isEmpty {
                    emptyState
                } else {
                    shopList
                }
            }
            .navigationTitle("Shops")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { isAddingNew = true } label: {
                        Label("Add Shop", systemImage: "plus")
                    }
                }
            }
            .navigationDestination(for: EtsyShop.self) { shop in
                ShopDetailView(shop: shop)
            }
            .sheet(isPresented: $isAddingNew) {
                ShopFormView()
            }
        }
        .onChange(of: shops) { _, newShops in
            shopStore.restoreSelection(from: newShops)
        }
    }

    // MARK: - Subviews

    private var shopList: some View {
        List(shops) { shop in
            Button {
                shopStore.select(shop)
                navigationPath.append(shop)
            } label: {
                ShopRowView(shop: shop, isActive: shop.shopId == shopStore.selectedShop?.shopId)
            }
            .buttonStyle(.plain)
        }
        .listStyle(.plain)
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("No Shops Yet", systemImage: "storefront")
        } description: {
            Text("Add your Etsy shops to get started.")
        } actions: {
            Button("Add Shop") { isAddingNew = true }
                .buttonStyle(.bordered)
        }
    }
}

// MARK: - ShopRowView

private struct ShopRowView: View {
    let shop: EtsyShop
    let isActive: Bool

    var body: some View {
        HStack(spacing: 12) {
            shopIcon
            VStack(alignment: .leading, spacing: 3) {
                Text(shop.title)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                Text("@\(shop.shopName)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            if isActive {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Color.accentColor)
                    .font(.title3)
            }
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }

    private var shopIcon: some View {
        Group {
            if let uiImage = ShopImageResolver.resolve(shop.iconImageName) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
            } else {
                Color(.systemGray5)
                    .overlay {
                        Image(systemName: "storefront")
                            .font(.system(size: 28))
                            .foregroundStyle(.secondary)
                    }
            }
        }
        .frame(width: 56, height: 56)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}

// MARK: - Preview

#Preview {
    ShopsView()
        .modelContainer(for: EtsyShop.self, inMemory: true)
        .environment(ShopStore())
}
