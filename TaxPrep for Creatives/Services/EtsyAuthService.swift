// EtsyAuthService.swift
// TaxPrep for Creatives
//
// Manages Etsy OAuth 2.0 + PKCE authentication: authorization flow, token
// exchange, token refresh, and secure storage via Keychain.
//
// Injected into the SwiftUI environment from TaxPrep_for_CreativesApp:
//   .environment(authService)
//
// Consumed in views with:
//   @Environment(EtsyAuthService.self) private var authService

import Foundation
import AuthenticationServices
import CryptoKit
import Observation

// MARK: - Token Response

/// Codable model for Etsy's OAuth token endpoint response.
/// Uses explicit CodingKeys (not etsyDecoder) because this comes from the
/// OAuth token endpoint, not the Etsy API v3 data endpoints.
struct EtsyTokenResponse: Codable {
    let accessToken: String
    let tokenType: String
    let expiresIn: Int
    let refreshToken: String

    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case tokenType = "token_type"
        case expiresIn = "expires_in"
        case refreshToken = "refresh_token"
    }
}

// MARK: - Auth Service

@Observable
final class EtsyAuthService {

    // MARK: - Published State

    /// True while a token exchange or refresh is in progress.
    private(set) var isAuthenticating = false

    /// Non-nil when the most recent auth operation failed.
    private(set) var authError: AuthError?

    // MARK: - Error Types

    enum AuthError: LocalizedError, Equatable {
        case pkceGenerationFailed
        case invalidAuthorizationURL
        case missingAuthorizationCode
        case stateMismatch
        case tokenExchangeFailed(String)
        case tokenRefreshFailed(String)
        case networkError(String)
        case userCancelled

        var errorDescription: String? {
            switch self {
            case .pkceGenerationFailed:
                "Failed to generate PKCE challenge."
            case .invalidAuthorizationURL:
                "Could not build authorization URL."
            case .missingAuthorizationCode:
                "No authorization code received from Etsy."
            case .stateMismatch:
                "State parameter mismatch — possible CSRF attack."
            case .tokenExchangeFailed(let msg):
                "Token exchange failed: \(msg)"
            case .tokenRefreshFailed(let msg):
                "Token refresh failed: \(msg)"
            case .networkError(let msg):
                "Network error: \(msg)"
            case .userCancelled:
                "Authentication was cancelled."
            }
        }
    }

    // MARK: - PKCE

    /// Generates a cryptographically random code verifier (43 base64url characters).
    private func generateCodeVerifier() -> String {
        var buffer = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, buffer.count, &buffer)
        return Data(buffer)
            .base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    /// Computes the S256 code challenge from a code verifier using SHA-256.
    private func generateCodeChallenge(from verifier: String) -> String {
        let data = Data(verifier.utf8)
        let hash = SHA256.hash(data: data)
        return Data(hash)
            .base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    // MARK: - Authorization URL

    /// Builds the Etsy OAuth authorization URL with PKCE parameters.
    /// Returns the URL, code_verifier (needed for token exchange), and state (for CSRF validation).
    private func buildAuthorizationURL() -> (url: URL, codeVerifier: String, state: String)? {
        let codeVerifier = generateCodeVerifier()
        let codeChallenge = generateCodeChallenge(from: codeVerifier)
        let state = UUID().uuidString

        var components = URLComponents(string: "https://www.etsy.com/oauth/connect")
        components?.queryItems = [
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "client_id", value: EtsyAPIKeys.clientId),
            URLQueryItem(name: "redirect_uri", value: EtsyAPIKeys.redirectURI),
            URLQueryItem(name: "scope", value: EtsyAPIKeys.scopes),
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "code_challenge", value: codeChallenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
        ]

        guard let url = components?.url else { return nil }
        return (url, codeVerifier, state)
    }

    // MARK: - Authenticate

    /// Performs the full OAuth 2.0 + PKCE flow for a given shop.
    ///
    /// The `WebAuthenticationSession` must be passed in from the calling View's
    /// `@Environment(\.webAuthenticationSession)` because it is a SwiftUI environment value
    /// that can only be accessed within a View body.
    ///
    /// - Parameters:
    ///   - shopId: The shop's numeric ID, used to namespace tokens in the Keychain.
    ///   - session: The SwiftUI `WebAuthenticationSession` from the calling View's environment.
    /// - Returns: `true` if authentication succeeded and tokens are stored.
    @MainActor
    func authenticate(shopId: Int, using session: WebAuthenticationSession) async -> Bool {
        isAuthenticating = true
        authError = nil
        defer { isAuthenticating = false }

        // 1. Build the authorization URL + PKCE values
        guard let authParams = buildAuthorizationURL() else {
            authError = .invalidAuthorizationURL
            return false
        }

        // 2. Present the web auth session and await redirect
        let callbackURL: URL
        do {
            callbackURL = try await session.authenticate(
                using: authParams.url,
                callbackURLScheme: EtsyAPIKeys.callbackURLScheme,
                preferredBrowserSession: .ephemeral
            )
        } catch let error as ASWebAuthenticationSessionError where error.code == .canceledLogin {
            authError = .userCancelled
            return false
        } catch {
            authError = .networkError(error.localizedDescription)
            return false
        }

        // 3. Parse the callback URL for code and state
        guard let components = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false),
              let queryItems = components.queryItems else {
            authError = .missingAuthorizationCode
            return false
        }

        guard let code = queryItems.first(where: { $0.name == "code" })?.value else {
            // Check if Etsy returned an error instead
            if let errorMsg = queryItems.first(where: { $0.name == "error" })?.value {
                authError = .tokenExchangeFailed(errorMsg)
            } else {
                authError = .missingAuthorizationCode
            }
            return false
        }

        guard let returnedState = queryItems.first(where: { $0.name == "state" })?.value,
              returnedState == authParams.state else {
            authError = .stateMismatch
            return false
        }

        // 4. Exchange the authorization code for tokens
        return await exchangeCodeForTokens(
            code: code,
            codeVerifier: authParams.codeVerifier,
            shopId: shopId
        )
    }

    // MARK: - Token Exchange

    /// Exchanges the authorization code + PKCE verifier for access and refresh tokens.
    @MainActor
    private func exchangeCodeForTokens(code: String, codeVerifier: String, shopId: Int) async -> Bool {
        guard let url = URL(string: "https://api.etsy.com/v3/public/oauth/token") else {
            authError = .tokenExchangeFailed("Invalid token URL")
            return false
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")

        let bodyParams: [(String, String)] = [
            ("grant_type", "authorization_code"),
            ("client_id", EtsyAPIKeys.clientId),
            ("redirect_uri", EtsyAPIKeys.redirectURI),
            ("code", code),
            ("code_verifier", codeVerifier),
        ]
        request.httpBody = bodyParams
            .map { "\($0.0)=\($0.1.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? $0.1)" }
            .joined(separator: "&")
            .data(using: .utf8)

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse,
                  (200...299).contains(httpResponse.statusCode) else {
                let body = String(data: data, encoding: .utf8) ?? "Unknown error"
                authError = .tokenExchangeFailed(body)
                return false
            }

            let tokenResponse = try JSONDecoder().decode(EtsyTokenResponse.self, from: data)
            saveTokens(tokenResponse, for: shopId)
            return true
        } catch {
            authError = .networkError(error.localizedDescription)
            return false
        }
    }

    // MARK: - Token Refresh

    /// Refreshes the access token using the stored refresh token.
    /// Returns `true` if successful. Returns `false` if the user needs to re-authenticate
    /// (e.g., refresh token expired after 90 days, or user changed their Etsy password).
    @MainActor
    func refreshAccessToken(for shopId: Int) async -> Bool {
        guard let refreshToken = KeychainHelper.retrieve(key: refreshTokenKey(for: shopId)) else {
            return false
        }

        guard let url = URL(string: "https://api.etsy.com/v3/public/oauth/token") else {
            return false
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")

        let bodyParams: [(String, String)] = [
            ("grant_type", "refresh_token"),
            ("client_id", EtsyAPIKeys.clientId),
            ("refresh_token", refreshToken),
        ]
        request.httpBody = bodyParams
            .map { "\($0.0)=\($0.1.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? $0.1)" }
            .joined(separator: "&")
            .data(using: .utf8)

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse else { return false }

            if httpResponse.statusCode == 401 {
                // Refresh token expired or invalidated (e.g., password change).
                // Clear tokens so the UI shows the re-authentication prompt.
                clearTokens(for: shopId)
                return false
            }

            guard (200...299).contains(httpResponse.statusCode) else {
                let body = String(data: data, encoding: .utf8) ?? "Unknown error"
                authError = .tokenRefreshFailed(body)
                return false
            }

            let tokenResponse = try JSONDecoder().decode(EtsyTokenResponse.self, from: data)
            saveTokens(tokenResponse, for: shopId)
            return true
        } catch {
            authError = .networkError(error.localizedDescription)
            return false
        }
    }

    // MARK: - Token Access

    /// Retrieves the current access token for a shop, refreshing if expired.
    /// Returns nil if the user needs to re-authenticate.
    @MainActor
    func validAccessToken(for shopId: Int) async -> String? {
        guard let accessToken = KeychainHelper.retrieve(key: accessTokenKey(for: shopId)) else {
            return nil
        }

        // Check if token is expired (with 60-second buffer for clock skew)
        if let expiryString = KeychainHelper.retrieve(key: tokenExpiryKey(for: shopId)),
           let expiry = Double(expiryString) {
            let expiryDate = Date(timeIntervalSince1970: expiry)
            if expiryDate.timeIntervalSinceNow < 60 {
                // Token expired or about to expire — try to refresh
                let refreshed = await refreshAccessToken(for: shopId)
                if refreshed {
                    return KeychainHelper.retrieve(key: accessTokenKey(for: shopId))
                } else {
                    return nil
                }
            }
        }

        return accessToken
    }

    // MARK: - Connection Status

    /// Returns true if tokens exist in the Keychain for the given shop.
    func isConnected(shopId: Int) -> Bool {
        KeychainHelper.retrieve(key: accessTokenKey(for: shopId)) != nil
    }

    // MARK: - Disconnect

    /// Clears all stored tokens for a given shop.
    func clearTokens(for shopId: Int) {
        KeychainHelper.delete(key: accessTokenKey(for: shopId))
        KeychainHelper.delete(key: refreshTokenKey(for: shopId))
        KeychainHelper.delete(key: tokenExpiryKey(for: shopId))
    }

    // MARK: - Keychain Key Helpers (namespaced by shopId)

    private func accessTokenKey(for shopId: Int) -> String {
        "etsy_access_token_\(shopId)"
    }

    private func refreshTokenKey(for shopId: Int) -> String {
        "etsy_refresh_token_\(shopId)"
    }

    private func tokenExpiryKey(for shopId: Int) -> String {
        "etsy_token_expiry_\(shopId)"
    }

    // MARK: - Token Persistence

    private func saveTokens(_ response: EtsyTokenResponse, for shopId: Int) {
        try? KeychainHelper.save(key: accessTokenKey(for: shopId), value: response.accessToken)
        try? KeychainHelper.save(key: refreshTokenKey(for: shopId), value: response.refreshToken)
        let expiry = Date().addingTimeInterval(TimeInterval(response.expiresIn)).timeIntervalSince1970
        try? KeychainHelper.save(key: tokenExpiryKey(for: shopId), value: String(expiry))
    }
}
