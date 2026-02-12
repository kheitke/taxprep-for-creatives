// ShopImageResolverTests.swift
// TaxPrep for CreativesTests
//
// Tests for ShopImageResolver scheme routing and edge cases.
// ShopImageResolver is a pure function — no SwiftData or async needed.

import Testing
@testable import TaxPrep_for_Creatives

@Suite("ShopImageResolver")
struct ShopImageResolverTests {

    // MARK: - Nil / empty input

    @Test("nil input returns nil")
    func nilInputReturnsNil() {
        #expect(ShopImageResolver.resolve(nil) == nil)
    }

    @Test("empty string returns nil")
    func emptyStringReturnsNil() {
        #expect(ShopImageResolver.resolve("") == nil)
    }

    // MARK: - Remote URL (https://)

    @Test("https:// URL returns nil synchronously")
    func httpsURLReturnsNil() {
        #expect(ShopImageResolver.resolve("https://img.etsystatic.com/shop/banner.jpg") == nil)
    }

    @Test("http:// URL returns nil synchronously")
    func httpURLReturnsNil() {
        #expect(ShopImageResolver.resolve("http://example.com/image.png") == nil)
    }

    @Test("https:// URL is detected as remote")
    func httpsIsRemote() {
        #expect(ShopImageResolver.isRemote("https://img.etsystatic.com/banner.jpg") == true)
    }

    @Test("http:// URL is detected as remote")
    func httpIsRemote() {
        #expect(ShopImageResolver.isRemote("http://example.com/banner.jpg") == true)
    }

    @Test("bundle:// URL is not remote")
    func bundleSchemeIsNotRemote() {
        #expect(ShopImageResolver.isRemote("bundle://atelier-banner") == false)
    }

    @Test("asset:// URL is not remote")
    func assetSchemeIsNotRemote() {
        #expect(ShopImageResolver.isRemote("asset://nicks-icon") == false)
    }

    @Test("nil is not remote")
    func nilIsNotRemote() {
        #expect(ShopImageResolver.isRemote(nil) == false)
    }

    // MARK: - Bundle scheme

    @Test("bundle:// resolves atelier-banner.png from app bundle")
    func bundleSchemeResolvesKnownFile() {
        // atelier-banner.png is included in the app bundle under Resources
        let image = ShopImageResolver.resolve("bundle://atelier-banner")
        #expect(image != nil)
    }

    @Test("bundle:// returns nil for non-existent file")
    func bundleSchemeReturnsNilForMissingFile() {
        #expect(ShopImageResolver.resolve("bundle://this-file-does-not-exist-xyz") == nil)
    }

    // MARK: - Asset catalog scheme

    @Test("asset:// returns nil for name not in catalog")
    func assetSchemeReturnsNilForMissingAsset() {
        // "nicks-icon" is a loose bundle file, not in the asset catalog —
        // so asset:// should return nil for it.
        #expect(ShopImageResolver.resolve("asset://nicks-icon") == nil)
    }

    // MARK: - Legacy plain name (no scheme)

    @Test("plain name with no scheme falls back to bundle file lookup")
    func plainNameFallsBackToBundle() {
        // atelier-banner has no scheme prefix — should resolve via legacy path
        let image = ShopImageResolver.resolve("atelier-banner")
        #expect(image != nil)
    }

    @Test("plain name that doesn't exist returns nil")
    func plainNameMissingReturnsNil() {
        #expect(ShopImageResolver.resolve("totally-nonexistent-image-abc123") == nil)
    }
}
