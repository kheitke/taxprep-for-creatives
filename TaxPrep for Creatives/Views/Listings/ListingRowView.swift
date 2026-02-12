// ListingRowView.swift
// TaxPrep for Creatives
//
// Row cell for the Listings list. Mimics the Etsy Seller app layout:
// square thumbnail | title (bold, 2 lines) | "{qty} in stock • {price}" | owner chip

import SwiftUI

struct ListingRowView: View {
    let listing: ListingData
    /// The CachedListing is passed for access to ownerPersonUUID and scalar fields
    /// without re-decoding JSON.
    let cached: CachedListing
    /// Pre-resolved owner Person for avatar display.
    let owner: Person?

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            thumbnail
            VStack(alignment: .leading, spacing: 4) {
                Text(listing.title)
                    .font(.body.weight(.semibold))
                    .lineLimit(2)
                    .foregroundStyle(.primary)

                HStack(spacing: 4) {
                    Text("\(listing.quantity) in stock")
                    Text("•")
                    Text(listing.price.formatted)
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)

                if listing.isDigital {
                    Label("Digital", systemImage: "arrow.down.circle")
                        .font(.caption)
                        .foregroundStyle(Color.accentColor)
                }
            }
            Spacer(minLength: 0)
            if let owner {
                ownerChip(for: owner)
            }
        }
        .padding(.vertical, 4)
    }

    // MARK: - Subviews

    @ViewBuilder
    private var thumbnail: some View {
        if let imageName = cached.primaryImageName {
            if ShopImageResolver.isRemote(imageName) {
                AsyncImage(url: URL(string: imageName)) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFill()
                    case .failure:
                        placeholderImage
                    default:
                        ProgressView()
                            .frame(width: 72, height: 72)
                    }
                }
                .frame(width: 72, height: 72)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            } else if let uiImage = ShopImageResolver.resolve(imageName) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 72, height: 72)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            } else {
                placeholderImage
            }
        } else {
            placeholderImage
        }
    }

    private var placeholderImage: some View {
        RoundedRectangle(cornerRadius: 8)
            .fill(Color(.systemGray5))
            .frame(width: 72, height: 72)
            .overlay {
                Image(systemName: listing.isDigital ? "doc.fill" : "photo")
                    .font(.title2)
                    .foregroundStyle(.secondary)
            }
    }

    private func ownerChip(for person: Person) -> some View {
        Group {
            if let image = person.avatarImage {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 28, height: 28)
                    .clipShape(Circle())
            } else {
                Circle()
                    .fill(Color.accentColor.opacity(0.15))
                    .frame(width: 28, height: 28)
                    .overlay {
                        Text(String(person.name.prefix(1)).uppercased())
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.accentColor)
                    }
            }
        }
    }
}
