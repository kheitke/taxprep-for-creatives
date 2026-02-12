// ShopImageResolver.swift
// TaxPrep for Creatives
//
// Resolves shop image URL strings to UIImage, supporting three schemes:
//
//   bundle://filename   — loose file in the app bundle (Resources folder)
//                         e.g. "bundle://atelier-banner" → atelier-banner.png
//
//   asset://name        — image in Assets.xcassets
//                         e.g. "asset://nicks-icon"
//
//   https://...         — remote URL (returns nil synchronously; use AsyncImage
//                         in SwiftUI for remote images once the Etsy API is live)
//
// Plain strings without a scheme are treated as asset names for backwards
// compatibility (e.g. the old "nicks-icon" value still resolves correctly).

import UIKit

enum ShopImageResolver {

    /// Resolves a shop image URL string to a UIImage.
    /// Returns nil if the string is nil, the resource cannot be found, or the
    /// URL is a remote https:// link (must be loaded asynchronously).
    static func resolve(_ urlString: String?) -> UIImage? {
        guard let urlString, !urlString.isEmpty else { return nil }

        if urlString.hasPrefix("bundle://") {
            return fromBundle(String(urlString.dropFirst("bundle://".count)))
        }

        if urlString.hasPrefix("asset://") {
            return UIImage(named: String(urlString.dropFirst("asset://".count)))
        }

        if urlString.hasPrefix("https://") || urlString.hasPrefix("http://") {
            // Remote URL — must be loaded asynchronously via AsyncImage.
            // Return nil here so the caller shows a placeholder.
            return nil
        }

        // Legacy: plain name with no scheme — check asset catalog then bundle.
        return UIImage(named: urlString) ?? fromBundle(urlString)
    }

    /// Returns true if the URL string points to a remote image that requires
    /// async loading (use SwiftUI AsyncImage instead of this resolver).
    static func isRemote(_ urlString: String?) -> Bool {
        guard let urlString else { return false }
        return urlString.hasPrefix("https://") || urlString.hasPrefix("http://")
    }

    // MARK: - Private

    private static func fromBundle(_ name: String) -> UIImage? {
        for ext in ["png", "jpg", "jpeg", "webp"] {
            if let path = Bundle.main.path(forResource: name, ofType: ext),
               let img = UIImage(contentsOfFile: path) {
                return img
            }
        }
        return nil
    }
}
