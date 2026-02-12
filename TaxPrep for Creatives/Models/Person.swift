// Person.swift
// TaxPrep for Creatives
//
// SwiftData model for a person associated with one or more shops.
// Roles (owner / collaborator) are derived from EtsyShop relationships,
// not stored on Person directly.
// Avatar is stored as compressed JPEG data (max 500×500px) to match Etsy's icon size.

import Foundation
import SwiftData
import UIKit

@Model
final class Person {
    var name: String
    /// JPEG-compressed avatar, resized to at most 500×500 before storage.
    var avatarData: Data?
    var createdAt: Date
    /// Stable identifier used to reference this Person from other models (e.g. CachedListing.ownerPersonUUID).
    /// More reliable than persistentModelID across store migrations.
    @Attribute(.unique) var personUUID: UUID

    init(name: String, avatarData: Data? = nil) {
        self.name       = name
        self.avatarData = avatarData
        self.createdAt  = Date()
        self.personUUID = UUID()
    }

    /// Decoded avatar image for display.
    var avatarImage: UIImage? {
        guard let data = avatarData else { return nil }
        return UIImage(data: data)
    }
}

// MARK: - UIImage helpers

extension UIImage {
    /// Scales the image down so its longest edge is at most `maxSize` points,
    /// then returns JPEG-compressed data. Preserves aspect ratio.
    func avatarData(maxSize: CGFloat = 500, compressionQuality: CGFloat = 0.8) -> Data? {
        let scale = min(maxSize / max(size.width, size.height), 1.0)
        let targetSize = CGSize(width: size.width * scale, height: size.height * scale)

        let renderer = UIGraphicsImageRenderer(size: targetSize)
        let resized = renderer.image { _ in
            draw(in: CGRect(origin: .zero, size: targetSize))
        }
        return resized.jpegData(compressionQuality: compressionQuality)
    }
}
