// EtsyShop.swift
// TaxPrep for Creatives
//
// SwiftData model representing an Etsy shop.
// Etsy API fields come from the shops_r scope.
// Local fields (owner, collaborators, createdAt) are managed in-app only.

import Foundation
import SwiftData

@Model
final class EtsyShop {
    // MARK: - Etsy API fields

    /// Etsy's numeric shop identifier. Marked unique to prevent duplicates.
    @Attribute(.unique) var shopId: Int

    /// The shop's URL handle (e.g. "NicksNaks").
    var shopName: String

    /// Human-readable shop title / display name (e.g. "Nick's Naks").
    var title: String

    /// Welcome message shown on the Etsy shop page.
    var welcomeMessage: String

    /// Canonical Etsy shop URL.
    /// Note: named `shopUrl` (lowercase u) so JSONDecoder.etsyDecoder can map
    /// `shop_url` → `shopUrl` without custom CodingKeys.
    var shopUrl: String

    // MARK: - Bundled image resource names

    /// Name of a bundled image asset used as the shop icon thumbnail.
    var iconImageName: String?

    /// Name of a bundled image asset used as the shop banner.
    var bannerImageName: String?

    // MARK: - Financial accounts (local, not from Etsy API)

    /// UUID string of the FinancialAccount used for deposit (revenue) for this shop.
    var depositAccountUUID: String?

    /// UUID string of the FinancialAccount used for expenses/fees for this shop.
    var expenseAccountUUID: String?

    // MARK: - Local relationships (not from Etsy API)

    /// The owner of this shop. Nullified (not deleted) if the Person is removed.
    @Relationship(deleteRule: .nullify) var owner: Person?

    /// Collaborators associated with this shop. Nullified if a Person is removed.
    @Relationship(deleteRule: .nullify) var collaborators: [Person]

    // MARK: - Metadata

    var createdAt: Date

    init(
        shopId: Int,
        shopName: String,
        title: String,
        welcomeMessage: String,
        shopUrl: String,
        iconImageName: String? = nil,
        bannerImageName: String? = nil,
        owner: Person? = nil,
        collaborators: [Person] = [],
        createdAt: Date = Date()
    ) {
        self.shopId = shopId
        self.shopName = shopName
        self.title = title
        self.welcomeMessage = welcomeMessage
        self.shopUrl = shopUrl
        self.iconImageName = iconImageName
        self.bannerImageName = bannerImageName
        self.owner = owner
        self.collaborators = collaborators
        self.createdAt = createdAt
    }
}
