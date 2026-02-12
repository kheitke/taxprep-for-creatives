// ListingFilterSheet.swift
// TaxPrep for Creatives
//
// Sheet for filtering the Listings list by owner Person.
// Presents a list of people who own at least one listing in the current shop,
// plus an "All Owners" option to clear the filter.

import SwiftUI
import SwiftData

struct ListingFilterSheet: View {
    /// The current owner UUID filter (nil = show all). Binding so changes propagate immediately.
    @Binding var filterOwnerUUID: String?
    /// All cached listings for the current shop, used to derive which owners have listings.
    let cachedListings: [CachedListing]
    /// All people in the store.
    let allPeople: [Person]

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                // "All Owners" clears the filter
                Button {
                    filterOwnerUUID = nil
                    dismiss()
                } label: {
                    HStack {
                        Label("All Owners", systemImage: "person.2")
                        Spacer()
                        if filterOwnerUUID == nil {
                            Image(systemName: "checkmark")
                                .foregroundStyle(Color.accentColor)
                        }
                    }
                }
                .foregroundStyle(.primary)

                // One row per person who has at least one listing in this shop
                ForEach(ownersWithListings) { person in
                    Button {
                        filterOwnerUUID = person.personUUID.uuidString
                        dismiss()
                    } label: {
                        HStack(spacing: 12) {
                            avatarView(for: person)
                            Text(person.name)
                                .foregroundStyle(.primary)
                            Spacer()
                            if filterOwnerUUID == person.personUUID.uuidString {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(Color.accentColor)
                            }
                        }
                    }
                }

                // "Unassigned" — listings with no owner
                if hasUnassignedListings {
                    Button {
                        filterOwnerUUID = "__unassigned__"
                        dismiss()
                    } label: {
                        HStack {
                            Label("Unassigned", systemImage: "person.slash")
                            Spacer()
                            if filterOwnerUUID == "__unassigned__" {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(Color.accentColor)
                            }
                        }
                    }
                    .foregroundStyle(.primary)
                }
            }
            .navigationTitle("Filter by Owner")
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

    // MARK: - Helpers

    /// People who own at least one listing in the current shop's cached listings.
    private var ownersWithListings: [Person] {
        let ownerUUIDs = Set(cachedListings.compactMap { $0.ownerPersonUUID })
        return allPeople.filter { ownerUUIDs.contains($0.personUUID.uuidString) }
    }

    private var hasUnassignedListings: Bool {
        cachedListings.contains { $0.ownerPersonUUID == nil }
    }

    @ViewBuilder
    private func avatarView(for person: Person) -> some View {
        if let image = person.avatarImage {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 32, height: 32)
                .clipShape(Circle())
        } else {
            Circle()
                .fill(Color.accentColor.opacity(0.15))
                .frame(width: 32, height: 32)
                .overlay {
                    Text(String(person.name.prefix(1)).uppercased())
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                }
        }
    }
}
