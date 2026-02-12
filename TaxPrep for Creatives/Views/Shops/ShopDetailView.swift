// ShopDetailView.swift
// TaxPrep for Creatives
//
// Shows full details for a single shop: banner, icon, name, welcome message,
// owner, collaborators, and a placeholder "Connect Etsy Account" button.

import SwiftUI
import SwiftData
import UIKit

struct ShopDetailView: View {
    let shop: EtsyShop

    @Environment(ShopStore.self) private var shopStore
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Person.createdAt) private var allPeople: [Person]
    @Query private var allCachedReceipts: [CachedReceipt]

    @State private var showingConnectAlert = false
    /// Which team role the people picker is adding for.
    @State private var addingRole: TeamRole? = nil
    /// Sort mode for the Top Sellers section.
    @State private var topSellerSort: TopSellerSort = .revenue

    enum TopSellerSort: String, CaseIterable {
        case revenue = "Revenue"
        case unitsSold = "Units Sold"
    }

    /// Aggregated top-seller rows for this shop, sorted by the current sort mode.
    private struct SellerRow: Identifiable {
        let id: Int           // listingId
        let title: String
        let unitsSold: Int
        let revenue: Double
    }

    private var topSellers: [SellerRow] {
        let shopReceipts = allCachedReceipts
            .filter { $0.shopId == shop.shopId }
            .compactMap { $0.toReceipt() }

        // Aggregate by listingId across all transactions
        var byListing: [Int: (title: String, units: Int, revenue: Double)] = [:]
        for receipt in shopReceipts {
            for tx in receipt.transactions {
                let existing = byListing[tx.listingId]
                byListing[tx.listingId] = (
                    title: tx.title,
                    units: (existing?.units ?? 0) + tx.quantity,
                    revenue: (existing?.revenue ?? 0) + tx.lineTotal
                )
            }
        }

        let rows = byListing.map { id, value in
            SellerRow(id: id, title: value.title, unitsSold: value.units, revenue: value.revenue)
        }

        switch topSellerSort {
        case .revenue:   return rows.sorted { $0.revenue > $1.revenue }
        case .unitsSold: return rows.sorted { $0.unitsSold > $1.unitsSold }
        }
    }

    enum TeamRole: Identifiable {
        case owner, collaborator
        var id: String { switch self { case .owner: "owner"; case .collaborator: "collaborator" } }
    }

    private var isActiveShop: Bool {
        shopStore.selectedShop?.shopId == shop.shopId
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                bannerSection
                infoSection
                    .padding(.top, 8)
                teamSection
                topSellersSection
                connectSection
            }
        }
        .navigationTitle(shop.title)
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if isActiveShop {
                    Label("Active Shop", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(Color.accentColor)
                        .font(.subheadline)
                } else {
                    Button("Select Shop") {
                        shopStore.select(shop)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }
            }
        }
        .alert("Coming Soon", isPresented: $showingConnectAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Etsy API integration is pending approval. Once live, you'll be able to connect your account and sync real orders automatically.")
        }
        .sheet(item: $addingRole) { role in
            TeamMemberPickerSheet(
                role: role,
                shop: shop,
                allPeople: allPeople
            ) { selected in
                assignPerson(selected, as: role)
            }
        }
    }

    // MARK: - Team assignment

    private func assignPerson(_ person: Person, as role: TeamRole) {
        switch role {
        case .owner:
            shop.owner = person
        case .collaborator:
            if !shop.collaborators.contains(where: { $0.persistentModelID == person.persistentModelID }) {
                shop.collaborators.append(person)
            }
        }
        try? modelContext.save()
    }

    private func removeOwner() {
        shop.owner = nil
        try? modelContext.save()
    }

    private func removeCollaborator(_ person: Person) {
        shop.collaborators.removeAll { $0.persistentModelID == person.persistentModelID }
        try? modelContext.save()
    }

    // MARK: - Banner

    private var bannerSection: some View {
        Group {
            if let uiImage = ShopImageResolver.resolve(shop.bannerImageName) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity)
                    .frame(height: 220)
                    .clipped()
            } else {
                Rectangle()
                    .fill(Color.accentColor.opacity(0.12))
                    .frame(height: 220)
                    .overlay {
                        Image(systemName: "storefront")
                            .font(.system(size: 48))
                            .foregroundStyle(Color.accentColor.opacity(0.4))
                    }
            }
        }
    }

    // MARK: - Info

    private var infoSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 14) {
                shopIconLarge
                VStack(alignment: .leading, spacing: 4) {
                    Text(shop.title)
                        .font(.title2.bold())
                    Text("@\(shop.shopName)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    if !shop.shopUrl.isEmpty, let url = URL(string: shop.shopUrl) {
                        Link("View on Etsy", destination: url)
                            .font(.caption)
                    }
                }
            }

            if !shop.welcomeMessage.isEmpty {
                Text(shop.welcomeMessage)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .padding(.top, 4)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Team

    private var teamSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Team")
                    .font(.headline)
                Spacer()
            }
            .padding(.horizontal)
            .padding(.bottom, 10)

            // Owner row
            teamSectionHeader("Owner") {
                if shop.owner == nil {
                    Button {
                        addingRole = .owner
                    } label: {
                        Label("Add Owner", systemImage: "plus.circle")
                            .font(.subheadline)
                    }
                }
            }

            if let owner = shop.owner {
                personRow(person: owner, label: "Owner")
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) { removeOwner() } label: {
                            Label("Remove", systemImage: "person.fill.xmark")
                        }
                    }
            } else {
                Text("None")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal)
                    .padding(.bottom, 8)
            }

            // Collaborators
            teamSectionHeader("Collaborators") {
                Button {
                    addingRole = .collaborator
                } label: {
                    Label("Add", systemImage: "plus.circle")
                        .font(.subheadline)
                }
            }

            if shop.collaborators.isEmpty {
                Text("None")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal)
                    .padding(.bottom, 8)
            } else {
                ForEach(shop.collaborators) { collaborator in
                    personRow(person: collaborator, label: "Collaborator")
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                removeCollaborator(collaborator)
                            } label: {
                                Label("Remove", systemImage: "person.fill.xmark")
                            }
                        }
                }
            }
        }
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func teamSectionHeader(_ title: String, @ViewBuilder action: () -> some View) -> some View {
        HStack {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .padding(.leading)
            Spacer()
            action().padding(.trailing)
        }
        .padding(.bottom, 4)
    }

    private func personRow(person: Person, label: String) -> some View {
        HStack(spacing: 12) {
            if let img = person.avatarImage {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 40, height: 40)
                    .clipShape(.circle)
            } else {
                Circle()
                    .fill(Color(.systemGray5))
                    .frame(width: 40, height: 40)
                    .overlay {
                        Image(systemName: "person.fill")
                            .foregroundStyle(.secondary)
                    }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(person.name)
                    .font(.subheadline.weight(.medium))
                Text(label)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.horizontal)
        .padding(.vertical, 6)
    }

    // MARK: - Top Sellers

    private var topSellersSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Top Sellers")
                    .font(.headline)
                Spacer()
                Picker("Sort by", selection: $topSellerSort) {
                    ForEach(TopSellerSort.allCases, id: \.self) {
                        Text($0.rawValue).tag($0)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 180)
            }
            .padding(.horizontal)
            .padding(.bottom, 10)

            if topSellers.isEmpty {
                Text("No sales data yet.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal)
                    .padding(.bottom, 8)
            } else {
                ForEach(Array(topSellers.prefix(10).enumerated()), id: \.element.id) { index, row in
                    topSellerRow(row, rank: index + 1)
                }
            }
        }
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func topSellerRow(_ row: SellerRow, rank: Int) -> some View {
        HStack(spacing: 12) {
            // Rank badge
            Text("\(rank)")
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)
                .frame(width: 24, alignment: .center)

            VStack(alignment: .leading, spacing: 2) {
                Text(row.title)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                HStack(spacing: 8) {
                    Label("\(row.unitsSold) sold", systemImage: "shippingbox")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("·")
                        .foregroundStyle(.secondary)
                        .font(.caption)
                    Text(row.revenue, format: .currency(code: "USD"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
        }
        .padding(.horizontal)
        .padding(.vertical, 6)
    }

    // MARK: - Connect

    private var connectSection: some View {
        Button {
            showingConnectAlert = true
        } label: {
            Label("Connect Etsy Account", systemImage: "link.circle")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
        .padding()
    }

    // MARK: - Icon

    private var shopIconLarge: some View {
        Group {
            if let uiImage = ShopImageResolver.resolve(shop.iconImageName) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
            } else {
                Color(.systemGray5)
                    .overlay {
                        Image(systemName: "storefront")
                            .font(.system(size: 32))
                            .foregroundStyle(.secondary)
                    }
            }
        }
        .frame(width: 72, height: 72)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(Color(.systemGray4), lineWidth: 1)
        )
    }
}

// MARK: - TeamMemberPickerSheet

/// Sheet for selecting a Person from the full people list to assign a team role.
private struct TeamMemberPickerSheet: View {
    let role: ShopDetailView.TeamRole
    let shop: EtsyShop
    let allPeople: [Person]
    let onSelect: (Person) -> Void

    @Environment(\.dismiss) private var dismiss

    /// People not already filling this exact slot.
    private var candidates: [Person] {
        switch role {
        case .owner:
            // Exclude the current owner
            return allPeople.filter { $0.persistentModelID != shop.owner?.persistentModelID }
        case .collaborator:
            // Exclude people already in collaborators list
            let existing = Set(shop.collaborators.map(\.persistentModelID))
            return allPeople.filter { !existing.contains($0.persistentModelID) }
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if candidates.isEmpty {
                    ContentUnavailableView {
                        Label("No People Available", systemImage: "person.slash")
                    } description: {
                        Text("Add people from the People tab first.")
                    }
                } else {
                    List(candidates) { person in
                        Button {
                            onSelect(person)
                            dismiss()
                        } label: {
                            HStack(spacing: 12) {
                                personAvatar(person)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(person.name)
                                        .font(.body.weight(.medium))
                                        .foregroundStyle(.primary)
                                }
                                Spacer()
                                Image(systemName: "plus.circle")
                                    .foregroundStyle(Color.accentColor)
                            }
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(.plain)
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle(role == .owner ? "Assign Owner" : "Add Collaborator")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func personAvatar(_ person: Person) -> some View {
        Group {
            if let img = person.avatarImage {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
            } else {
                Color(.systemGray5)
                    .overlay {
                        Image(systemName: "person.fill")
                            .foregroundStyle(.secondary)
                    }
            }
        }
        .frame(width: 40, height: 40)
        .clipShape(.circle)
    }
}
