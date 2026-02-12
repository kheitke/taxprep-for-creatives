// ListingDetailView.swift
// TaxPrep for Creatives
//
// Full detail view for a single listing.
// Shows listing metadata and allows assigning an owner Person.

import SwiftUI
import SwiftData

struct ListingDetailView: View {
    @Bindable var cached: CachedListing
    @Query(sort: \Person.name) private var allPeople: [Person]
    @Environment(\.modelContext) private var modelContext
    @State private var showingOwnerPicker = false

    private var listing: ListingData? { cached.toListing() }

    private var owner: Person? {
        guard let uuid = cached.ownerPersonUUID else { return nil }
        return allPeople.first { $0.personUUID.uuidString == uuid }
    }

    var body: some View {
        List {
            if let listing {
                // MARK: Thumbnail + status header
                thumbnailSection(for: listing)

                // MARK: Owner
                Section {
                    ownerRow
                } header: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Owner")
                        Text("The team member responsible for this listing. Tap to change.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .textCase(nil)
                    }
                }

                // MARK: Description
                if !listing.description.isEmpty {
                    Section("Description") {
                        Text(listing.description)
                            .font(.body)
                            .foregroundStyle(.primary)
                    }
                }

                // MARK: Tags
                if !listing.tags.isEmpty {
                    Section("Tags") {
                        FlowTagsView(tags: listing.tags)
                    }
                }

                // MARK: Details
                Section("Details") {
                    LabeledContent("Listing ID", value: String(listing.listingId))
                    LabeledContent("Price", value: listing.price.formatted)
                    LabeledContent("In Stock", value: "\(listing.quantity)")
                }
            }
        }
        .navigationTitle(listing?.title ?? "Listing")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingOwnerPicker) {
            ListingOwnerPickerSheet(
                allPeople: allPeople,
                currentOwnerUUID: cached.ownerPersonUUID
            ) { selected in
                cached.ownerPersonUUID = selected?.personUUID.uuidString
                try? modelContext.save()
            }
        }
    }

    // MARK: - Subviews

    @ViewBuilder
    private func thumbnailSection(for listing: ListingData) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 12) {
                // Photo
                HStack {
                    Spacer()
                    if let imageName = cached.primaryImageName,
                       !ShopImageResolver.isRemote(imageName),
                       let uiImage = ShopImageResolver.resolve(imageName) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 200)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    } else if let imageName = cached.primaryImageName,
                              ShopImageResolver.isRemote(imageName) {
                        AsyncImage(url: URL(string: imageName)) { phase in
                            switch phase {
                            case .success(let image):
                                image.resizable().scaledToFit()
                                    .frame(maxHeight: 200)
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                            default:
                                listingPlaceholder
                            }
                        }
                    } else {
                        listingPlaceholder
                    }
                    Spacer()
                }

                // Status badge row
                HStack(spacing: 8) {
                    stateBadge(for: listing.listingState)
                    if listing.isDigital {
                        digitalBadge
                    }
                }
            }
            .listRowBackground(Color.clear)
        }
    }

    private var listingPlaceholder: some View {
        RoundedRectangle(cornerRadius: 12)
            .fill(Color(.systemGray5))
            .frame(width: 160, height: 160)
            .overlay {
                Image(systemName: listing?.isDigital == true ? "doc.fill" : "photo")
                    .font(.largeTitle)
                    .foregroundStyle(.secondary)
            }
    }

    private var ownerRow: some View {
        Button {
            showingOwnerPicker = true
        } label: {
            HStack(spacing: 12) {
                if let owner {
                    if let image = owner.avatarImage {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 36, height: 36)
                            .clipShape(Circle())
                    } else {
                        Circle()
                            .fill(Color.accentColor.opacity(0.15))
                            .frame(width: 36, height: 36)
                            .overlay {
                                Text(String(owner.name.prefix(1)).uppercased())
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Color.accentColor)
                            }
                    }
                    Text(owner.name)
                        .foregroundStyle(.primary)
                } else {
                    Image(systemName: "person.slash")
                        .frame(width: 36, height: 36)
                        .foregroundStyle(.secondary)
                    Text("Unassigned")
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
    }

    @ViewBuilder
    private func stateBadge(for state: String) -> some View {
        switch state {
        case "active":
            Text("Active")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(Color.green, in: Capsule())
        case "inactive":
            Text("Inactive")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color(.secondaryLabel))
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(Color(.systemGray5), in: Capsule())
        case "draft":
            Text("Draft")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color(.secondaryLabel))
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(Color(.systemGray5), in: Capsule())
        default:
            Text(state.capitalized)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color(.secondaryLabel))
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(Color(.systemGray5), in: Capsule())
        }
    }

    private var digitalBadge: some View {
        Text("Digital")
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Color.accentColor)
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(Color.accentColor.opacity(0.12), in: Capsule())
    }
}

// MARK: - Flow Tags

/// Simple wrapping layout for tag chips.
private struct FlowTagsView: View {
    let tags: [String]

    var body: some View {
        // Use a simple wrapping text approach
        VStack(alignment: .leading, spacing: 6) {
            let rows = makeRows()
            ForEach(rows.indices, id: \.self) { rowIndex in
                HStack(spacing: 6) {
                    ForEach(rows[rowIndex], id: \.self) { tag in
                        Text(tag)
                            .font(.caption)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color(.systemGray5))
                            .clipShape(Capsule())
                    }
                }
            }
        }
    }

    private func makeRows() -> [[String]] {
        // Simple: up to 3 tags per row
        var rows: [[String]] = []
        var current: [String] = []
        for tag in tags {
            current.append(tag)
            if current.count == 3 {
                rows.append(current)
                current = []
            }
        }
        if !current.isEmpty { rows.append(current) }
        return rows
    }
}

// MARK: - Owner Picker Sheet

struct ListingOwnerPickerSheet: View {
    let allPeople: [Person]
    let currentOwnerUUID: String?
    let onSelect: (Person?) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                // Clear owner option
                Button {
                    onSelect(nil)
                    dismiss()
                } label: {
                    HStack {
                        Image(systemName: "person.slash")
                            .frame(width: 36)
                            .foregroundStyle(.secondary)
                        Text("Unassigned")
                            .foregroundStyle(.primary)
                        Spacer()
                        if currentOwnerUUID == nil {
                            Image(systemName: "checkmark")
                                .foregroundStyle(Color.accentColor)
                        }
                    }
                }

                ForEach(allPeople) { person in
                    Button {
                        onSelect(person)
                        dismiss()
                    } label: {
                        HStack(spacing: 12) {
                            if let image = person.avatarImage {
                                Image(uiImage: image)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 36, height: 36)
                                    .clipShape(Circle())
                            } else {
                                Circle()
                                    .fill(Color.accentColor.opacity(0.15))
                                    .frame(width: 36, height: 36)
                                    .overlay {
                                        Text(String(person.name.prefix(1)).uppercased())
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(Color.accentColor)
                                    }
                            }
                            Text(person.name)
                                .foregroundStyle(.primary)
                            Spacer()
                            if currentOwnerUUID == person.personUUID.uuidString {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(Color.accentColor)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Assign Owner")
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
}
