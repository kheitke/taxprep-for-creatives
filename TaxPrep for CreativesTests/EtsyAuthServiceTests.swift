// EtsyAuthServiceTests.swift
// TaxPrep for CreativesTests
//
// Tests for EtsyAuthService (PKCE, authorization URL, connection status)
// and KeychainHelper (save, retrieve, delete, overwrite).
// None of these tests hit the network or require real Etsy authentication.

import Testing
import Foundation
@testable import TaxPrep_for_Creatives

// MARK: - PKCE Tests

@Suite("PKCE Generation")
struct PKCETests {

    let authService = EtsyAuthService()

    @Test("code verifier is at least 43 characters")
    func codeVerifierLength() {
        let verifier = authService.generateCodeVerifier()
        #expect(verifier.count >= 43)
    }

    @Test("code verifier contains only base64url characters")
    func codeVerifierCharacterSet() {
        let verifier = authService.generateCodeVerifier()
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        let allValid = verifier.unicodeScalars.allSatisfy { allowed.contains($0) }
        #expect(allValid, "Verifier contains invalid characters: \(verifier)")
    }

    @Test("code verifier has no base64 padding characters")
    func codeVerifierNoPadding() {
        let verifier = authService.generateCodeVerifier()
        #expect(!verifier.contains("="))
        #expect(!verifier.contains("+"))
        #expect(!verifier.contains("/"))
    }

    @Test("successive code verifiers are unique")
    func codeVerifiersAreUnique() {
        let v1 = authService.generateCodeVerifier()
        let v2 = authService.generateCodeVerifier()
        #expect(v1 != v2)
    }

    @Test("code challenge is deterministic for same verifier")
    func codeChallengeIsDeterministic() {
        let verifier = "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"
        let c1 = authService.generateCodeChallenge(from: verifier)
        let c2 = authService.generateCodeChallenge(from: verifier)
        #expect(c1 == c2)
    }

    @Test("code challenge differs for different verifiers")
    func codeChallengesDifferForDifferentVerifiers() {
        let v1 = authService.generateCodeVerifier()
        let v2 = authService.generateCodeVerifier()
        let c1 = authService.generateCodeChallenge(from: v1)
        let c2 = authService.generateCodeChallenge(from: v2)
        #expect(c1 != c2)
    }

    @Test("code challenge contains only base64url characters")
    func codeChallengeCharacterSet() {
        let verifier = authService.generateCodeVerifier()
        let challenge = authService.generateCodeChallenge(from: verifier)
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        let allValid = challenge.unicodeScalars.allSatisfy { allowed.contains($0) }
        #expect(allValid, "Challenge contains invalid characters: \(challenge)")
    }

    @Test("code challenge has no base64 padding")
    func codeChallengeNoPadding() {
        let verifier = authService.generateCodeVerifier()
        let challenge = authService.generateCodeChallenge(from: verifier)
        #expect(!challenge.contains("="))
        #expect(!challenge.contains("+"))
        #expect(!challenge.contains("/"))
    }
}

// MARK: - Authorization URL Tests

@Suite("Authorization URL")
struct AuthorizationURLTests {

    let authService = EtsyAuthService()

    @Test("buildAuthorizationURL returns a non-nil result")
    func urlIsNotNil() {
        let result = authService.buildAuthorizationURL()
        #expect(result != nil)
    }

    @Test("URL uses HTTPS and points to etsy.com")
    func urlSchemeAndHost() {
        guard let result = authService.buildAuthorizationURL() else {
            Issue.record("buildAuthorizationURL returned nil")
            return
        }
        #expect(result.url.scheme == "https")
        #expect(result.url.host == "www.etsy.com")
    }

    @Test("URL path is /oauth/connect")
    func urlPath() {
        guard let result = authService.buildAuthorizationURL() else {
            Issue.record("buildAuthorizationURL returned nil")
            return
        }
        #expect(result.url.path == "/oauth/connect" || result.url.path() == "/oauth/connect")
    }

    @Test("URL contains all required OAuth query parameters")
    func urlContainsRequiredParams() {
        guard let result = authService.buildAuthorizationURL() else {
            Issue.record("buildAuthorizationURL returned nil")
            return
        }
        let components = URLComponents(url: result.url, resolvingAgainstBaseURL: false)
        let params = components?.queryItems ?? []
        let paramNames = Set(params.map(\.name))

        let required: Set<String> = [
            "response_type", "client_id", "redirect_uri",
            "scope", "state", "code_challenge", "code_challenge_method"
        ]
        for name in required {
            #expect(paramNames.contains(name), "Missing required parameter: \(name)")
        }
    }

    @Test("response_type is 'code'")
    func responseTypeIsCode() {
        guard let result = authService.buildAuthorizationURL() else {
            Issue.record("buildAuthorizationURL returned nil")
            return
        }
        let components = URLComponents(url: result.url, resolvingAgainstBaseURL: false)
        let value = components?.queryItems?.first(where: { $0.name == "response_type" })?.value
        #expect(value == "code")
    }

    @Test("code_challenge_method is S256")
    func challengeMethodIsS256() {
        guard let result = authService.buildAuthorizationURL() else {
            Issue.record("buildAuthorizationURL returned nil")
            return
        }
        let components = URLComponents(url: result.url, resolvingAgainstBaseURL: false)
        let value = components?.queryItems?.first(where: { $0.name == "code_challenge_method" })?.value
        #expect(value == "S256")
    }

    @Test("state is a valid UUID string")
    func stateIsUUID() {
        guard let result = authService.buildAuthorizationURL() else {
            Issue.record("buildAuthorizationURL returned nil")
            return
        }
        #expect(UUID(uuidString: result.state) != nil, "State is not a valid UUID: \(result.state)")
    }

    @Test("successive calls produce different state values")
    func stateIsUnique() {
        let r1 = authService.buildAuthorizationURL()
        let r2 = authService.buildAuthorizationURL()
        #expect(r1?.state != r2?.state)
    }

    @Test("successive calls produce different code verifiers")
    func verifiersAreUnique() {
        let r1 = authService.buildAuthorizationURL()
        let r2 = authService.buildAuthorizationURL()
        #expect(r1?.codeVerifier != r2?.codeVerifier)
    }
}

// MARK: - EtsyTokenResponse Decoding Tests

@Suite("EtsyTokenResponse")
struct EtsyTokenResponseTests {

    @Test("decodes a valid token response JSON")
    func decodesValidJSON() throws {
        let json = """
        {
            "access_token": "12345.abcdefg",
            "token_type": "Bearer",
            "expires_in": 3600,
            "refresh_token": "67890.hijklmn"
        }
        """
        let data = Data(json.utf8)
        let response = try JSONDecoder().decode(EtsyTokenResponse.self, from: data)

        #expect(response.accessToken == "12345.abcdefg")
        #expect(response.tokenType == "Bearer")
        #expect(response.expiresIn == 3600)
        #expect(response.refreshToken == "67890.hijklmn")
    }

    @Test("decoding fails when access_token is missing")
    func failsWithoutAccessToken() {
        let json = """
        {
            "token_type": "Bearer",
            "expires_in": 3600,
            "refresh_token": "67890.hijklmn"
        }
        """
        let data = Data(json.utf8)
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(EtsyTokenResponse.self, from: data)
        }
    }

    @Test("decoding fails when refresh_token is missing")
    func failsWithoutRefreshToken() {
        let json = """
        {
            "access_token": "12345.abcdefg",
            "token_type": "Bearer",
            "expires_in": 3600
        }
        """
        let data = Data(json.utf8)
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(EtsyTokenResponse.self, from: data)
        }
    }
}

// MARK: - KeychainHelper Tests

@Suite("KeychainHelper")
struct KeychainHelperTests {

    /// Unique service name per test run to avoid collisions with real app data.
    private let testService = "com.taxprepforcreatives.tests.\(UUID().uuidString)"

    @Test("save and retrieve round-trip")
    func saveAndRetrieve() throws {
        let key = "test_key_\(UUID().uuidString)"
        try KeychainHelper.save(key: key, value: "hello", service: testService)
        let retrieved = KeychainHelper.retrieve(key: key, service: testService)
        #expect(retrieved == "hello")

        // Clean up
        KeychainHelper.delete(key: key, service: testService)
    }

    @Test("retrieve returns nil for nonexistent key")
    func retrieveNonexistent() {
        let result = KeychainHelper.retrieve(key: "nonexistent_\(UUID().uuidString)", service: testService)
        #expect(result == nil)
    }

    @Test("delete removes stored value")
    func deleteRemovesValue() throws {
        let key = "test_delete_\(UUID().uuidString)"
        try KeychainHelper.save(key: key, value: "temporary", service: testService)
        KeychainHelper.delete(key: key, service: testService)
        let retrieved = KeychainHelper.retrieve(key: key, service: testService)
        #expect(retrieved == nil)
    }

    @Test("delete of nonexistent key does not throw")
    func deleteNonexistentIsSafe() {
        // Should not crash or throw
        KeychainHelper.delete(key: "nonexistent_\(UUID().uuidString)", service: testService)
    }

    @Test("overwrite updates existing value")
    func overwriteUpdatesValue() throws {
        let key = "test_overwrite_\(UUID().uuidString)"
        try KeychainHelper.save(key: key, value: "first", service: testService)
        try KeychainHelper.save(key: key, value: "second", service: testService)
        let retrieved = KeychainHelper.retrieve(key: key, service: testService)
        #expect(retrieved == "second")

        // Clean up
        KeychainHelper.delete(key: key, service: testService)
    }

    @Test("different keys are isolated")
    func keysAreIsolated() throws {
        let key1 = "key_a_\(UUID().uuidString)"
        let key2 = "key_b_\(UUID().uuidString)"
        try KeychainHelper.save(key: key1, value: "value_a", service: testService)
        try KeychainHelper.save(key: key2, value: "value_b", service: testService)

        #expect(KeychainHelper.retrieve(key: key1, service: testService) == "value_a")
        #expect(KeychainHelper.retrieve(key: key2, service: testService) == "value_b")

        // Clean up
        KeychainHelper.delete(key: key1, service: testService)
        KeychainHelper.delete(key: key2, service: testService)
    }

    @Test("empty string can be stored and retrieved")
    func emptyStringRoundTrip() throws {
        let key = "test_empty_\(UUID().uuidString)"
        try KeychainHelper.save(key: key, value: "", service: testService)
        let retrieved = KeychainHelper.retrieve(key: key, service: testService)
        #expect(retrieved == "")

        // Clean up
        KeychainHelper.delete(key: key, service: testService)
    }
}

// MARK: - Connection Status Tests

@Suite("Connection Status")
struct ConnectionStatusTests {

    private let testService = "com.taxprepforcreatives.tests.\(UUID().uuidString)"

    @Test("isConnected returns false when no tokens stored")
    func notConnectedByDefault() {
        let authService = EtsyAuthService()
        // Use an arbitrary shopId that has no tokens
        #expect(!authService.isConnected(shopId: 99999999))
    }

    @Test("clearTokens removes all three token keys")
    func clearTokensRemovesAll() throws {
        // Manually store tokens using the same key pattern as EtsyAuthService
        let shopId = 88888888
        try KeychainHelper.save(key: "etsy_access_token_\(shopId)", value: "at")
        try KeychainHelper.save(key: "etsy_refresh_token_\(shopId)", value: "rt")
        try KeychainHelper.save(key: "etsy_token_expiry_\(shopId)", value: "12345")

        let authService = EtsyAuthService()
        #expect(authService.isConnected(shopId: shopId))

        authService.clearTokens(for: shopId)

        #expect(!authService.isConnected(shopId: shopId))
        #expect(KeychainHelper.retrieve(key: "etsy_refresh_token_\(shopId)") == nil)
        #expect(KeychainHelper.retrieve(key: "etsy_token_expiry_\(shopId)") == nil)
    }

    @Test("tokens for different shops are isolated")
    func shopsAreIsolated() throws {
        let shopA = 77777771
        let shopB = 77777772

        try KeychainHelper.save(key: "etsy_access_token_\(shopA)", value: "token_a")
        try KeychainHelper.save(key: "etsy_access_token_\(shopB)", value: "token_b")

        let authService = EtsyAuthService()
        #expect(authService.isConnected(shopId: shopA))
        #expect(authService.isConnected(shopId: shopB))

        authService.clearTokens(for: shopA)

        #expect(!authService.isConnected(shopId: shopA))
        #expect(authService.isConnected(shopId: shopB))

        // Clean up
        authService.clearTokens(for: shopB)
    }
}

// MARK: - AuthError Tests

@Suite("AuthError")
struct AuthErrorTests {

    @Test("all error cases have non-nil descriptions")
    func allErrorsHaveDescriptions() {
        let errors: [EtsyAuthService.AuthError] = [
            .pkceGenerationFailed,
            .invalidAuthorizationURL,
            .missingAuthorizationCode,
            .stateMismatch,
            .tokenExchangeFailed("test"),
            .tokenRefreshFailed("test"),
            .networkError("test"),
            .userCancelled,
        ]
        for error in errors {
            #expect(error.errorDescription != nil, "Missing description for \(error)")
        }
    }

    @Test("error descriptions include associated message")
    func errorDescriptionsIncludeMessage() {
        let error = EtsyAuthService.AuthError.tokenExchangeFailed("bad request")
        #expect(error.errorDescription?.contains("bad request") == true)
    }

    @Test("errors are Equatable")
    func errorsAreEquatable() {
        #expect(EtsyAuthService.AuthError.userCancelled == .userCancelled)
        #expect(EtsyAuthService.AuthError.stateMismatch != .userCancelled)
        #expect(EtsyAuthService.AuthError.networkError("a") == .networkError("a"))
        #expect(EtsyAuthService.AuthError.networkError("a") != .networkError("b"))
    }
}
