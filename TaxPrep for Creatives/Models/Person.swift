// Person.swift
// TaxPrep for Creatives
//
// SwiftData model for shop people: owners, collaborators, or both.
// Avatar is stored as compressed JPEG data (max 256×256px) to keep the DB lean.

import Foundation
import SwiftData
import UIKit

enum PersonRole: String, Codable, CaseIterable {
    case owner        = "Owner"
    case collaborator = "Collaborator"
    case both         = "Owner & Collaborator"
}

@Model
final class Person {
    var name: String
    var role: PersonRole
    /// JPEG-compressed avatar, resized to at most 256×256 before storage.
    var avatarData: Data?
    var createdAt: Date

    init(name: String, role: PersonRole, avatarData: Data? = nil) {
        self.name      = name
        self.role      = role
        self.avatarData = avatarData
        self.createdAt = Date()
    }

    /// Decoded avatar image for display.
    var avatarImage: UIImage? {
        guard let data = avatarData else { return nil }
        return UIImage(data: data)
    }
}

// MARK: - Avatar image helpers

extension UIImage {
    /// Scales the image down so its longest edge is at most `maxSize` points,
    /// then returns JPEG-compressed data. Preserves aspect ratio.
    func avatarData(maxSize: CGFloat = 256, compressionQuality: CGFloat = 0.8) -> Data? {
        let scale = min(maxSize / max(size.width, size.height), 1.0)
        let targetSize = CGSize(width: size.width * scale, height: size.height * scale)

        let renderer = UIGraphicsImageRenderer(size: targetSize)
        let resized = renderer.image { _ in
            draw(in: CGRect(origin: .zero, size: targetSize))
        }
        return resized.jpegData(compressionQuality: compressionQuality)
    }
}
